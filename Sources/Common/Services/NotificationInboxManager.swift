import Combine
import Foundation

/// Điều phối viên **duy nhất** của nhật ký toast cho Trung tâm thông báo: giữ trạng thái cho UI và
/// lưu qua [`NotificationInboxStore`](NotificationInboxStore.swift).
///
/// Đặt ở tầng `Common` (không phải `Services`) vì được gọi thẳng từ
/// [`ToastManager`](ToastManager.swift) — luật kiến trúc cấm `Services/**` gọi `ToastManager`.
/// Không `import SwiftUI`; UI observe qua Combine như [`NewChapterInboxManager`](../../Services/NewChapters/NewChapterInboxManager.swift).
///
/// ## `records` luôn là danh sách đủ (1.3.1410)
/// Nạp file **đồng bộ** ngay trong `init`, trước khi nhận toast đầu tiên — không còn bước nạp bất đồng bộ để toast hiện
/// sớm lúc mở app chen vào. Mọi thay đổi ghi **cả** danh sách xuống đĩa kèm số thứ tự tăng dần (`persist()`); xem doc
/// của `NotificationInboxStore` cho lỗi cũ (dòng cũ mất sau khi bấm đọc / vuốt xoá).
@MainActor
final class NotificationInboxManager: ObservableObject {
    static let shared = NotificationInboxManager()

    @Published private(set) var records: [NotificationInboxRecord]

    /// Số thứ tự bản chụp gửi xuống `NotificationInboxStore` — store bỏ bản cũ hơn bản đã ghi.
    private var revision = 0

    private init() {
        records = NotificationInboxStore.loadFromDisk()
    }

    /// Số toast chưa đọc — dùng cho badge chuông.
    var unreadCount: Int {
        records.reduce(0) { $0 + ($1.isRead ? 0 : 1) }
    }

    var hasUnread: Bool {
        records.contains { !$0.isRead }
    }

    /// Có dòng nào đã đọc để dọn không — dùng để bật/tắt mục "Xoá thông báo đã đọc".
    var hasRead: Bool {
        records.contains { $0.isRead }
    }

    /// Ghi một dòng vào nhật ký. Gọi từ `ToastManager.show` (toast vừa hiện), và gọi thẳng — **không** hiện toast — cho
    /// dòng dựng lúc mở app (tác vụ bị dừng vì app tắt, `InterruptedWorkInboxRecorder`). Bỏ qua chuỗi rỗng.
    func record(message: String, type: ToastType) {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        records.insert(NotificationInboxRecord(message: trimmed, type: type), at: 0)
        if records.count > NotificationInboxStore.maxRecords {
            records = Array(records.prefix(NotificationInboxStore.maxRecords))
        }
        persist()
    }

    /// Người dùng bấm vào **một** thông báo ⇒ chỉ thông báo đó thành đã đọc. Đã đọc rồi thì
    /// không ghi đĩa lại.
    func markRead(_ record: NotificationInboxRecord) {
        guard let index = records.firstIndex(where: { $0.id == record.id }), !records[index].isRead else { return }
        records[index].isRead = true
        persist()
    }

    func markAllRead() {
        guard records.contains(where: { !$0.isRead }) else { return }
        records = records.map { record in
            var copy = record
            copy.isRead = true
            return copy
        }
        persist()
    }

    func delete(_ record: NotificationInboxRecord) {
        let before = records.count
        records.removeAll { $0.id == record.id }
        guard records.count != before else { return }
        persist()
    }

    /// "Xoá thông báo đã đọc": chỉ bỏ các toast **đã** đọc, giữ lại phần chưa đọc để người dùng
    /// không mất thông báo mình còn chưa xem. Trả về số dòng đã xoá để View báo lại cho người dùng.
    @discardableResult
    func deleteRead() -> Int {
        let remaining = records.filter { !$0.isRead }
        let removed = records.count - remaining.count
        guard removed > 0 else { return 0 }
        records = remaining
        persist()
        return removed
    }

    /// Ghi bản chụp hiện tại xuống đĩa trên actor (không chạm đĩa trên main).
    private func persist() {
        revision += 1
        let snapshot = records
        let revision = revision
        Task { await NotificationInboxStore.shared.write(snapshot, revision: revision) }
    }
}
