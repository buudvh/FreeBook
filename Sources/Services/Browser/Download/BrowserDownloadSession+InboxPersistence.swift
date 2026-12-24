import Foundation

/// Giữ dòng tải file của trình duyệt ở màn Thông báo qua lần mở app sau (1.3.1421) — cùng cách với dòng tải model
/// (`ModelDownloadCenter+InboxPersistence`), ghi `notification_inbox/browser_downloads.json`:
/// - chỉ ghi khi thêm / bớt dòng hoặc đổi tên file, không ghi theo nhịp tiến độ;
/// - mở app mà file còn dòng "đang chạy" ⇒ lượt đó bị cắt vì app tắt ⇒ dựng thành dòng lỗi chờ "Bỏ qua";
/// - file đã tải xong mà chưa kịp cài / lưu ở hub (`BrowserDownloadHeldStore`) ghi riêng ở `heldFileName`: file nằm ở thư
///   mục tạm, không giữ qua lần mở sau ⇒ cũng thành dòng lỗi, nói rõ phải tải lại.
extension BrowserDownloadSession {
    static let inboxFileName = "browser_downloads"
    static let heldFileName = "browser_downloads_held"

    struct InboxEntry: Codable, Equatable {
        var id: UUID
        var fileName: String
        /// `nil` = đang chạy lúc ghi.
        var reason: String?
        var date: Date
    }

    /// Gọi từ `didSet` của `items` / `failures`.
    func inboxStateDidChange() {
        let snapshot = items.map { InboxEntry(id: $0.id, fileName: $0.fileName, reason: nil, date: $0.startedAt) }
            + failures.map { InboxEntry(id: $0.id, fileName: $0.fileName, reason: $0.reason, date: $0.date) }
        guard snapshot != savedInboxEntries else { return }
        savedInboxEntries = snapshot
        if snapshot.isEmpty {
            NotificationInboxStateFile.remove(name: Self.inboxFileName)
        } else {
            NotificationInboxStateFile.save(snapshot, name: Self.inboxFileName)
        }
    }

    /// Gọi một lần trong `init`.
    func restoreInboxEntries() {
        let saved = NotificationInboxStateFile.load([InboxEntry].self, name: Self.inboxFileName) ?? []
        let held = NotificationInboxStateFile.load([InboxEntry].self, name: Self.heldFileName) ?? []
        guard !saved.isEmpty || !held.isEmpty else { return }
        let restored = saved.map {
            Failure(
                id: $0.id, fileName: $0.fileName,
                reason: $0.reason ?? NotificationInboxStateFile.interruptedMessage, date: $0.date
            )
        } + held.map {
            Failure(id: $0.id, fileName: $0.fileName, reason: "App đã tắt trước khi cài / lưu file, hãy tải lại.", date: $0.date)
        }
        failures = restored
        NotificationInboxStateFile.remove(name: Self.heldFileName)
    }
}
