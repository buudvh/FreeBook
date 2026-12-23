import Foundation

/// Một ô trạng thái "đang chạy / lỗi" của **một** tác vụ nền trên đĩa (`NotificationInboxStateFile`), dùng chung cho Gộp
/// VietPhrase, Phiên âm lại và nhập truyện từ file (1.3.1412).
///
/// Chủ của tác vụ gọi `update` ở mọi lần đổi trạng thái — kể cả từng nhịp tiến độ — vì ô tự bỏ qua giá trị không đổi. Không
/// đồng bộ giữa các luồng: chủ giữ ô trong một type `@MainActor`.
struct NotificationInboxTaskStatusSlot {
    /// Tên file (không đuôi) trong `notification_inbox/`.
    let name: String
    /// Bản đã ghi gần nhất (`nil` = không có file).
    private var saved: NotificationInboxStateFile.TaskStatus?

    init(name: String) {
        self.name = name
    }

    /// Đọc trạng thái lần chạy trước để lại, gọi một lần lúc dựng chủ. Còn "đang chạy" ⇒ lượt đã bị cắt vì app tắt ⇒ trả
    /// (và ghi lại) thành lỗi `interruptedMessage`.
    mutating func restore() -> NotificationInboxStateFile.TaskStatus? {
        guard var status = NotificationInboxStateFile.load(NotificationInboxStateFile.TaskStatus.self, name: name) else {
            return nil
        }
        saved = status
        if status.kind == .running {
            status.kind = .failed
            status.message = NotificationInboxStateFile.interruptedMessage
            update(status)
        }
        return status
    }

    /// `nil` = không còn gì để giữ ⇒ xoá file.
    mutating func update(_ status: NotificationInboxStateFile.TaskStatus?) {
        guard status != saved else { return }
        saved = status
        if let status {
            NotificationInboxStateFile.save(status, name: name)
        } else {
            NotificationInboxStateFile.remove(name: name)
        }
    }
}
