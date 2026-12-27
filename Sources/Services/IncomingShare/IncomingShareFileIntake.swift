import Foundation

/// Đưa file app khác gửi vào về thư mục tạm của app (`BrowserDownloadFiles`), để đi chung đường nhập với file trình duyệt tải.
///
/// File ở `Documents/Inbox` (iOS chép sẵn cho app) và file trong App Group là của app ⇒ **chuyển**. File ở nơi khác (mở tại
/// chỗ, LiveContainer gửi thẳng đường dẫn gốc) là của người dùng ⇒ chỉ **chép**, không bao giờ xoá.
enum IncomingShareFileIntake {
    /// Gọi ngoài main: file phim có thể rất lớn. Người gọi đã bật quyền truy cập file nếu cần.
    static func adopt(_ source: URL, ownsSource: Bool = false) throws -> URL {
        let destination = try BrowserDownloadFiles.makeDestination(
            suggestedFilename: source.lastPathComponent,
            mimeType: nil
        )
        do {
            if ownsSource || isInInbox(source) {
                try FileManager.default.moveItem(at: source, to: destination)
            } else {
                try coordinatedCopy(from: source, to: destination)
            }
            return destination
        } catch {
            BrowserDownloadFiles.discard(destination)
            throw error
        }
    }

    /// Chờ iCloud / ứng dụng cung cấp file tải xong rồi mới chép.
    private static func coordinatedCopy(from source: URL, to destination: URL) throws {
        var coordinationError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: source, options: [], error: &coordinationError) { readable in
            do {
                try FileManager.default.copyItem(at: readable, to: destination)
            } catch {
                copyError = error
            }
        }
        if let error = copyError ?? coordinationError { throw error }
    }

    private static func isInInbox(_ url: URL) -> Bool {
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return false }
        let inbox = documents.appendingPathComponent("Inbox", isDirectory: true)
        return url.deletingLastPathComponent().standardizedFileURL.resolvingSymlinksInPath().path
            == inbox.standardizedFileURL.resolvingSymlinksInPath().path
    }
}
