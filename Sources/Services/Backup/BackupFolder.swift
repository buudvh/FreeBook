import Foundation

/// Chọn thư mục giữ bản sao lưu trong máy, và chuyển bản cũ sang đó.
///
/// Từ 1.3.1460 bản sao lưu nằm ở `Documents/Backups/` để thấy được trong app Tệp. Trước đó là
/// `applicationSupport/backups/`. Không dùng được thư mục mới thì ở lại thư mục cũ.
enum BackupFolder {
    static let directoryName = "Backups"

    static var legacyURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("backups", isDirectory: true)
    }

    /// Chỉ dựng đường dẫn, không tạo thư mục, không chuyển file (màn Dung lượng dùng).
    static var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(directoryName, isDirectory: true)
    }

    /// Chuyển bản cũ đúng một lần mỗi lần chạy app; `static let` lo việc nhiều luồng cùng hỏi.
    private static let migrateOnce: Void = migrateLegacyArchives()

    static func current() -> URL {
        _ = migrateOnce
        // Người dùng có thể xoá thư mục này trong app Tệp lúc app đang chạy ⇒ lần nào cũng bảo đảm nó còn.
        if ensureDirectory(documentsURL) { return documentsURL }
        _ = ensureDirectory(legacyURL)
        return legacyURL
    }

    static func contains(_ url: URL) -> Bool {
        let parent = canonicalPath(url.deletingLastPathComponent())
        return parent == canonicalPath(documentsURL) || parent == canonicalPath(legacyURL)
    }

    /// Hai thư mục cùng một ổ nên `moveItem` chỉ đổi chỗ, không chép dữ liệu: file luôn nguyên vẹn ở một trong hai nơi.
    /// Lỗi thì file ở lại chỗ cũ (`LocalBackupStore.list()` vẫn thấy) và lần mở app sau thử lại.
    private static func migrateLegacyArchives() {
        let fileManager = FileManager.default
        guard let files = try? fileManager.contentsOfDirectory(at: legacyURL, includingPropertiesForKeys: nil) else { return }
        let archives = files.filter { $0.pathExtension.lowercased() == BackupPaths.fileExtension }
        guard !archives.isEmpty else { return }
        guard ensureDirectory(documentsURL) else {
            AppLogger.shared.log("❌ [Backup] Không tạo được Documents/\(directoryName), giữ bản sao lưu ở chỗ cũ")
            return
        }

        var moved = 0
        for archive in archives {
            do {
                try fileManager.moveItem(at: archive, to: availableURL(for: archive.lastPathComponent, in: documentsURL))
                moved += 1
            } catch {
                AppLogger.shared.log("❌ [Backup] Không chuyển được \(archive.lastPathComponent): \(error.localizedDescription)")
            }
        }
        AppLogger.shared.log("💾 [Backup] Đã chuyển \(moved)/\(archives.count) bản sao lưu sang Documents/\(directoryName)")
    }

    private static func availableURL(for fileName: String, in directory: URL) -> URL {
        let original = directory.appendingPathComponent(fileName)
        var candidate = original
        var suffix = 1
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = directory
                .appendingPathComponent("\(original.deletingPathExtension().lastPathComponent)-\(suffix)")
                .appendingPathExtension(original.pathExtension)
            suffix += 1
        }
        return candidate
    }

    private static func ensureDirectory(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) { return isDirectory.boolValue }
        return (try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)) != nil
    }

    private static func canonicalPath(_ url: URL) -> String {
        url.standardizedFileURL.resolvingSymlinksInPath().path
    }
}
