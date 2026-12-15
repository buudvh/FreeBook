import Combine
import Foundation
import WebKit

/// Các lượt tải file của **một** trình duyệt người dùng (`BypassBrowserTabStore.downloads`) — `WKDownloadDelegate` cho mọi
/// `WKDownload` mà tab sinh ra (link `download`, phản hồi không hiển thị được / `Content-Disposition: attachment`).
///
/// - File lưu ở thư mục tạm `BrowserDownloadFiles` (tên theo `suggestedFilename` đã lọc, mỗi lượt một thư mục riêng).
/// - `items` cho dải tiến độ của trình duyệt: "đang tải" theo `download.progress`, rồi "đang nhập" từ lúc tải xong tới khi
///   người xử lý gọi `markDone`. Chỉ phát lại khi chữ hiển thị đổi (phần trăm nguyên / 0,1 MB) để dải không vẽ lại theo
///   từng gói mạng.
/// - Tải xong / lỗi báo qua `events` (`PresentationEventChannel` — người nghe là modifier xử lý file của trình duyệt).
///   Người dùng tự huỷ thì không báo lỗi.
/// - Trình duyệt đóng (store giải phóng) ⇒ `cancelAll()` huỷ lượt đang tải và xoá file dở; tải tiếp sau khi rời trình
///   duyệt nằm ngoài phạm vi.
///
/// Mọi hàm delegate của WebKit chạy trên main; tiến độ KVO được chuyển về main trước khi đụng `entries` / `items`.
final class BrowserDownloadSession: NSObject, ObservableObject, WKDownloadDelegate {
    struct Item: Identifiable, Equatable {
        enum Phase: Equatable {
            case downloading
            case processing
        }

        let id: UUID
        var fileName: String
        /// `nil` khi máy chủ không báo dung lượng (dải hiện số MB đã nhận).
        var fraction: Double?
        var receivedBytes: Int64
        var phase: Phase
    }

    enum Event: Sendable {
        case finished(id: UUID, fileURL: URL, fileName: String)
        case failed(fileName: String, reason: String)
    }

    @Published private(set) var items: [Item] = []
    let events = PresentationEventChannel<Event>(name: "BrowserDownload")

    private final class Entry {
        let id = UUID()
        let download: WKDownload
        var fileName: String
        var destination: URL?
        var progressObservation: NSKeyValueObservation?
        var isCancelled = false
        /// Mốc chữ đã phát gần nhất (phần trăm nguyên hoặc số lần 100 KB) — chống phát lại khi chữ không đổi.
        var lastPublishedStep: Int64 = -1

        init(download: WKDownload, fileName: String) {
            self.download = download
            self.fileName = fileName
        }
    }

    /// Lượt đang tải, khoá theo `WKDownload` (WebKit chỉ giữ delegate yếu ⇒ phải giữ ở đây). Chỉ dùng trên main.
    private var entries: [ObjectIdentifier: Entry] = [:]
    private static let unknownSizeStepBytes: Int64 = 100 * 1024

    override init() {
        super.init()
        DispatchQueue.global(qos: .utility).async {
            BrowserDownloadFiles.purgeStale()
        }
    }

    // MARK: - Điều khiển

    /// Nhận một lượt tải vừa sinh từ điều hướng (cả hai ngả `didBecome`).
    func attach(_ download: WKDownload, suggestedName: String? = nil) {
        download.delegate = self
        let name = Self.displayName(suggestedName: suggestedName, download: download)
        let entry = Entry(download: download, fileName: name)
        entries[ObjectIdentifier(download)] = entry
        entry.progressObservation = download.progress.observe(\.completedUnitCount, options: [.new]) { [weak self, weak entry] progress, _ in
            let completed = progress.completedUnitCount
            let total = progress.totalUnitCount
            let apply = {
                guard let self, let entry else { return }
                self.updateProgress(entry, completed: completed, total: total)
            }
            if Thread.isMainThread { apply() } else { DispatchQueue.main.async(execute: apply) }
        }
        items.append(Item(id: entry.id, fileName: name, fraction: nil, receivedBytes: 0, phase: .downloading))
        AppLogger.shared.log("⬇️ [BrowserDownload] Bắt đầu tải file .\(Self.extensionLabel(of: name))")
    }

    /// Người dùng bấm ✕ trên dải tiến độ. Lượt đã tải xong (đang nhập) không huỷ được — chỉ chờ.
    func cancel(id: UUID) {
        guard let key = entries.first(where: { $0.value.id == id })?.key, let entry = entries.removeValue(forKey: key) else {
            return
        }
        entry.isCancelled = true
        entry.progressObservation?.invalidate()
        items.removeAll { $0.id == id }
        let destination = entry.destination
        entry.download.cancel { _ in
            DispatchQueue.main.async {
                if let destination { BrowserDownloadFiles.discard(destination) }
            }
        }
        AppLogger.shared.log("⏹️ [BrowserDownload] Người dùng huỷ tải file .\(Self.extensionLabel(of: entry.fileName))")
    }

    /// Người xử lý file đã xếp chỗ xong (nhập / chia sẻ / lỗi) ⇒ bỏ dòng "đang nhập" khỏi dải.
    func markDone(id: UUID) {
        items.removeAll { $0.id == id }
    }

    /// Trình duyệt đóng: huỷ mọi lượt đang tải, xoá file dở.
    func cancelAll() {
        let running = entries.values.map(\.id)
        for id in running {
            cancel(id: id)
        }
    }

    // MARK: - WKDownloadDelegate

    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping (URL?) -> Void
    ) {
        guard let entry = entries[ObjectIdentifier(download)], !entry.isCancelled else {
            completionHandler(nil)
            return
        }
        do {
            let destination = try BrowserDownloadFiles.makeDestination(
                suggestedFilename: suggestedFilename,
                mimeType: response.mimeType
            )
            entry.destination = destination
            entry.fileName = destination.lastPathComponent
            updateItem(id: entry.id) { $0.fileName = destination.lastPathComponent }
            completionHandler(destination)
        } catch {
            completionHandler(nil)
            fail(entry, key: ObjectIdentifier(download), reason: error.localizedDescription)
        }
    }

    func downloadDidFinish(_ download: WKDownload) {
        let key = ObjectIdentifier(download)
        guard let entry = entries[key] else { return }
        guard let destination = entry.destination, FileManager.default.fileExists(atPath: destination.path) else {
            fail(entry, key: key, reason: "Không thấy file vừa tải trong thư mục tạm.")
            return
        }
        entries.removeValue(forKey: key)
        entry.progressObservation?.invalidate()
        updateItem(id: entry.id) {
            $0.phase = .processing
            $0.fraction = 1
        }
        let size = (try? FileManager.default.attributesOfItem(atPath: destination.path)[.size] as? Int64) ?? 0
        AppLogger.shared.log("✅ [BrowserDownload] Tải xong file .\(Self.extensionLabel(of: entry.fileName)) (\(size) byte)")
        events.send(.finished(id: entry.id, fileURL: destination, fileName: entry.fileName))
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        let key = ObjectIdentifier(download)
        guard let entry = entries[key] else { return }
        let nsError = error as NSError
        if entry.isCancelled || (nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled) {
            entries.removeValue(forKey: key)
            entry.progressObservation?.invalidate()
            items.removeAll { $0.id == entry.id }
            if let destination = entry.destination { BrowserDownloadFiles.discard(destination) }
            return
        }
        fail(entry, key: key, reason: error.localizedDescription)
    }

    // MARK: - Nội bộ

    private func fail(_ entry: Entry, key: ObjectIdentifier, reason: String) {
        entries.removeValue(forKey: key)
        entry.progressObservation?.invalidate()
        items.removeAll { $0.id == entry.id }
        if let destination = entry.destination { BrowserDownloadFiles.discard(destination) }
        AppLogger.shared.log("❌ [BrowserDownload] Tải file .\(Self.extensionLabel(of: entry.fileName)) lỗi: \(reason)")
        events.send(.failed(fileName: entry.fileName, reason: reason))
    }

    private func updateProgress(_ entry: Entry, completed: Int64, total: Int64) {
        guard entries[ObjectIdentifier(entry.download)] === entry else { return }
        let fraction: Double? = total > 0 ? min(1, max(0, Double(completed) / Double(total))) : nil
        let step = fraction.map { Int64($0 * 100) } ?? completed / Self.unknownSizeStepBytes
        guard step != entry.lastPublishedStep else { return }
        entry.lastPublishedStep = step
        updateItem(id: entry.id) {
            $0.fraction = fraction
            $0.receivedBytes = completed
        }
    }

    private func updateItem(id: UUID, _ change: (inout Item) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        change(&items[index])
    }

    private static func displayName(suggestedName: String?, download: WKDownload) -> String {
        if let suggestedName, !suggestedName.isEmpty { return suggestedName }
        let last = download.originalRequest?.url?.lastPathComponent ?? ""
        return (last.isEmpty || last == "/") ? "tệp tải về" : last
    }

    /// Chỉ ghi đuôi file vào log (tên file có thể lộ trang đang xem — tab ẩn danh không ghi host).
    private static func extensionLabel(of name: String) -> String {
        let ext = (name as NSString).pathExtension.lowercased()
        return ext.isEmpty ? "?" : ext
    }
}
