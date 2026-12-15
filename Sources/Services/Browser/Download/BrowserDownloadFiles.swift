import Foundation
import UniformTypeIdentifiers

/// Thư mục tạm của file trình duyệt người dùng tải về: `tmp/BrowserDownloads/<uuid>/<tên file>`.
///
/// - Mỗi lượt tải một thư mục `<uuid>` riêng ⇒ hai file cùng tên không bao giờ đè nhau (WebKit cũng báo lỗi nếu đích đã
///   có file), dọn một lượt = xoá cả thư mục của nó.
/// - File chỉ sống tới khi được xếp chỗ (nhập vào Kệ / tiện ích / giọng / sao lưu, hoặc bảng chia sẻ đóng) — người xử lý
///   gọi `discard`. Không phải kho dữ liệu lâu dài nên không khai `StorageUsageCategory`; lượt bỏ dở (app tắt giữa chừng)
///   bị `purgeStale` dọn ở lần mở trình duyệt sau, và iOS tự dọn `tmp/`.
/// - Mọi thao tác xoá chỉ chạy với đường dẫn nằm dưới `BrowserDownloads/` (`isInside`, cùng cách so của
///   `LocalMediaImportWorkspace`).
enum BrowserDownloadFiles {
    private static let folderName = "BrowserDownloads"
    /// Thư mục cũ hơn mốc này là rác của lượt bị tắt app giữa chừng — đủ xa để không đụng lượt đang nhập của phiên trước.
    private static let staleAge: TimeInterval = 30 * 60
    private static let maxBaseNameLength = 120
    private static let maxExtensionLength = 12
    /// Tên file trên đĩa giới hạn 255 **byte** UTF-8 — 120 chữ Hán (3 byte mỗi chữ) đã vượt ⇒ cắt thêm theo byte, chừa dư.
    private static let maxFileNameBytes = 240
    private static let fallbackBaseName = "tep-tai-ve"

    enum FileError: LocalizedError {
        case unsafePath

        var errorDescription: String? {
            switch self {
            case .unsafePath: return "Đường dẫn lưu file nằm ngoài thư mục tạm của trình duyệt."
            }
        }
    }

    /// Tạo thư mục riêng cho một lượt tải rồi trả đường dẫn đích (chưa có file) theo tên gợi ý đã lọc.
    static func makeDestination(suggestedFilename: String, mimeType: String?) throws -> URL {
        let directory = rootURL().appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: nil)
        let target = directory.appendingPathComponent(
            sanitizedFileName(suggestedFilename, mimeType: mimeType),
            isDirectory: false
        )
        guard isInside(target) else {
            try? FileManager.default.removeItem(at: directory)
            throw FileError.unsafePath
        }
        return target
    }

    /// Bỏ ký tự cấm trong tên file (`/ \ : * ? " < > |`, ký tự điều khiển, xuống dòng), bỏ dấu chấm / khoảng trắng hai
    /// đầu, cắt tên quá dài (≤ 120 ký tự và cả tên ≤ 240 byte UTF-8, giữ đuôi). Không có đuôi ⇒ đoán theo MIME của phản
    /// hồi (`UTType`). Rỗng ⇒ `tep-tai-ve`.
    static func sanitizedFileName(_ raw: String, mimeType: String?) -> String {
        let forbidden = CharacterSet(charactersIn: "/\\:*?\"<>|")
            .union(.controlCharacters)
            .union(.newlines)
        let cleaned = raw.components(separatedBy: forbidden).joined(separator: "_")
            .trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ".")))
        var base = (cleaned as NSString).deletingPathExtension
            .trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ".")))
        var ext = (cleaned as NSString).pathExtension
        if ext.isEmpty, let mimeType, let guessed = UTType(mimeType: mimeType)?.preferredFilenameExtension {
            ext = guessed
        }
        if base.isEmpty { base = fallbackBaseName }
        if base.count > maxBaseNameLength { base = String(base.prefix(maxBaseNameLength)) }
        if ext.count > maxExtensionLength { ext = "" }
        // Cắt từng ký tự (cụm grapheme, không xé đôi một chữ) tới khi cả tên vừa trần byte.
        while !base.isEmpty, fileName(base: base, ext: ext).utf8.count > maxFileNameBytes {
            base.removeLast()
        }
        base = base.trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ".")))
        if base.isEmpty { base = fallbackBaseName }
        return fileName(base: base, ext: ext)
    }

    private static func fileName(base: String, ext: String) -> String {
        ext.isEmpty ? base : "\(base).\(ext)"
    }

    /// Xoá thư mục `<uuid>` của file tải về (kể cả khi file đã bị chuyển đi nơi khác). Đường dẫn ngoài `BrowserDownloads/`
    /// ⇒ bỏ qua + log.
    static func discard(_ fileURL: URL) {
        let directory = fileURL.deletingLastPathComponent()
        guard isDownloadFolder(directory) else {
            AppLogger.shared.log("❌ [BrowserDownload] Từ chối xoá đường dẫn ngoài thư mục tạm của trình duyệt")
            return
        }
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        do {
            try FileManager.default.removeItem(at: directory)
        } catch {
            AppLogger.shared.log("❌ [BrowserDownload] Không xoá được file tạm: \(error.localizedDescription)")
        }
    }

    /// Dọn thư mục của các lượt bỏ dở cũ hơn `staleAge` (gọi lúc mở trình duyệt, ngoài main).
    static func purgeStale() {
        let keys: [URLResourceKey] = [.contentModificationDateKey]
        guard let children = try? FileManager.default.contentsOfDirectory(
            at: rootURL(),
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else { return }
        let cutoff = Date().addingTimeInterval(-staleAge)
        var removed = 0
        for child in children where isDownloadFolder(child) {
            let modified = (try? child.resourceValues(forKeys: Set(keys)))?.contentModificationDate ?? .distantPast
            guard modified < cutoff else { continue }
            if (try? FileManager.default.removeItem(at: child)) != nil { removed += 1 }
        }
        if removed > 0 {
            AppLogger.shared.log("🧹 [BrowserDownload] Dọn \(removed) thư mục tải bỏ dở")
        }
    }

    // MARK: - An toàn đường dẫn

    private static func rootURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(folderName, isDirectory: true)
    }

    /// Thư mục con **trực tiếp** của `BrowserDownloads/`.
    private static func isDownloadFolder(_ directory: URL) -> Bool {
        let name = directory.lastPathComponent
        guard !name.isEmpty, name != ".", name != "..", !name.contains("/") else { return false }
        return resolvedPath(directory.deletingLastPathComponent()) == resolvedPath(rootURL())
    }

    /// Đường dẫn có nằm dưới `BrowserDownloads/` không. Chỉ chuẩn hoá **thư mục cha** (luôn đã tồn tại lúc gọi) rồi ghép
    /// tên — iOS chỉ bỏ tiền tố `/private` của `tmp` khi đường dẫn đang tồn tại (lỗi 1.3.642 của `LocalMediaImportWorkspace`).
    private static func isInside(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        guard !name.isEmpty, name != ".", name != "..", !name.contains("/") else { return false }
        let root = resolvedPath(rootURL())
        let parent = resolvedPath(url.deletingLastPathComponent())
        return (parent + "/" + name).hasPrefix(root + "/")
    }

    private static func resolvedPath(_ url: URL) -> String {
        url.standardizedFileURL.resolvingSymlinksInPath().path
    }
}
