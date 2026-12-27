import Foundation

/// Trạng thái riêng của máy cho phần tải phim, nhạc lên Drive (`media_backup/state.json`), không vào bản sao lưu.
struct MediaBackupLocalState: Codable, Sendable, Equatable {
    /// Lượt tải lên dở: còn địa chỉ và muối thì mã hoá ra **đúng** các byte cũ, tải tiếp được từ chỗ dừng.
    struct UploadSession: Codable, Sendable, Equatable {
        let url: URL
        let salt: Data
        let sourceBytes: Int64
        let sourceModifiedAt: Date
        let startedAt: Date
    }

    /// Danh sách trên Drive ở lần đọc gần nhất, để hiện ngay khi chưa có mạng.
    var remoteFiles: [MediaBackupRemoteFile] = []
    /// Khoá các file từng có trên máy này: nhạc / giọng từng có mà nay mất nghĩa là người dùng đã xoá, đừng tải về lại.
    var seenKeys: Set<String> = []
    var uploadSessions: [String: UploadSession] = [:]
    /// Lượt tự động trước dừng giữa chừng ⇒ lần kiểm sau chạy tiếp, không đợi tới kỳ.
    var needsContinuation = false

    // MARK: - File

    static var directoryURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("media_backup", isDirectory: true)
    }

    /// Bản tải về dở và ZIP tạm; hệ thống dọn mất thì chỉ phải tải lại.
    static var cacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("media_backup", isDirectory: true)
    }

    private static var fileURL: URL { directoryURL.appendingPathComponent("state.json", isDirectory: false) }

    static func load() -> MediaBackupLocalState {
        guard let data = try? Data(contentsOf: fileURL) else { return MediaBackupLocalState() }
        do {
            return try JSONDecoder().decode(MediaBackupLocalState.self, from: data)
        } catch {
            AppLogger.shared.log("❌ [MediaBackup] Không đọc được trạng thái, làm lại từ đầu: \(error.localizedDescription)")
            return MediaBackupLocalState()
        }
    }

    func save() {
        do {
            try FileManager.default.createDirectory(at: Self.directoryURL, withIntermediateDirectories: true)
            try JSONEncoder().encode(self).write(to: Self.fileURL, options: .atomic)
        } catch {
            AppLogger.shared.log("❌ [MediaBackup] Không lưu được trạng thái: \(error.localizedDescription)")
        }
    }
}
