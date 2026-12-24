import Foundation
import Observation

/// File trình duyệt đã tải xong mà **cần người dùng quyết định** (cài tiện ích, nhập giọng, thêm bản sao lưu, lưu ra
/// ngoài) nhưng trình duyệt đã đóng ⇒ chờ ở mục "Cần xem" của sheet hub (1.3.1421, anh Bửu chọn "chờ trong hub" thay vì
/// bật hộp hỏi giữa lúc đang đọc). Trước đó app bỏ luôn các file này.
///
/// File vẫn nằm ở thư mục tạm của lượt tải (`BrowserDownloadFiles`): sống tới khi xử lý xong, bấm ×, hoặc tắt app. Chỉ giữ
/// danh sách; việc cài / nhập / chia sẻ do `BrowserDownloadProcessor` làm.
@MainActor
@Observable
final class BrowserDownloadHeldStore {
    static let shared = BrowserDownloadHeldStore()

    struct File: Identifiable {
        enum Kind {
            case extensionZip(ExtensionZipImporter.Preview)
            case voice(name: String, replacesExisting: Bool)
            case backup
            /// Loại app không dùng, hoặc không nhập được: lưu ra ngoài bằng bảng chia sẻ.
            case share
        }

        let id: UUID
        let fileURL: URL
        let fileName: String
        let byteCount: Int64
        let kind: Kind
        let date = Date()
        var isProcessing = false
    }

    private(set) var files: [File] = []

    private init() {}

    func add(id: UUID, fileURL: URL, fileName: String, kind: File.Kind) {
        let size = (try? FileManager.default.attributesOfItem(atPath: fileURL.path)[.size] as? Int64) ?? 0
        files.append(File(id: id, fileURL: fileURL, fileName: fileName, byteCount: size, kind: kind))
        save()
    }

    func file(id: UUID) -> File? {
        files.first { $0.id == id }
    }

    func setProcessing(_ isProcessing: Bool, id: UUID) {
        guard let index = files.firstIndex(where: { $0.id == id }) else { return }
        files[index].isProcessing = isProcessing
    }

    /// Bỏ khỏi danh sách và xoá file tạm (đã xử lý xong, hoặc người dùng bấm ×).
    func discard(id: UUID) {
        guard let file = file(id: id) else { return }
        files.removeAll { $0.id == id }
        BrowserDownloadFiles.discard(file.fileURL)
        save()
    }

    /// Tên file còn chờ, để lần mở app sau báo lại (`BrowserDownloadSession.restoreInboxEntries`).
    private func save() {
        guard !files.isEmpty else {
            NotificationInboxStateFile.remove(name: BrowserDownloadSession.heldFileName)
            return
        }
        let entries = files.map {
            BrowserDownloadSession.InboxEntry(id: $0.id, fileName: $0.fileName, reason: nil, date: $0.date)
        }
        NotificationInboxStateFile.save(entries, name: BrowserDownloadSession.heldFileName)
    }
}
