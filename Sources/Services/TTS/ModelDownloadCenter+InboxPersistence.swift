import Foundation

/// Giữ **dòng tải model** của màn Thông báo qua lần mở app sau (1.3.1410).
///
/// Anh Bửu 2026-12-23: "giờ ko lưu ram nữa, anh muốn xem được mọi thứ kể cả khi tắt app mở lại" — thay quyết định
/// 2026-10-07 (dòng chỉ sống trong phiên). Ghi `notification_inbox/model_downloads.json` qua
/// `NotificationInboxStateFile`:
/// - `entries` đổi theo từng nhịp tiến độ, nhưng `InboxEntry` của dòng đang chạy không mang số / lời tiến độ ⇒ chỉ
///   ghi khi thêm / bớt dòng hoặc dòng sang xong / lỗi.
/// - Mở app mà file còn dòng "đang chạy" (kể cả đang chờ lượt) ⇒ lượt đó đã bị cắt vì app tắt ⇒ dựng thành dòng lỗi
///   `NotificationInboxStateFile.interruptedMessage`, chờ "Bỏ qua" như dòng lỗi thường. File tải dở do từng đường tải
///   tự xử lý như trước (bấm tải lại).
extension ModelDownloadCenter {
    static let inboxFileName = "model_downloads"

    /// Bản gọn của một `Entry` đủ để vẽ lại dòng kết quả.
    struct InboxEntry: Codable, Equatable {
        enum State: String, Codable {
            case running
            case finished
            case failed
        }

        var id: String
        var title: String
        var state: State
        /// Lời của dòng xong / lỗi; rỗng khi đang chạy.
        var message = ""
        var startedAt: Date

        init(entry: Entry) {
            id = entry.id
            title = entry.title
            startedAt = entry.startedAt
            switch entry.state {
            case .running:
                state = .running
            case .finished:
                state = .finished
                message = entry.message
            case .failed(let reason):
                state = .failed
                message = reason
            }
        }

        /// Dòng dựng lại lúc mở app. Còn "đang chạy" ⇒ lượt đã bị cắt ⇒ thành dòng lỗi.
        var restoredEntry: Entry {
            switch state {
            case .running:
                let reason = NotificationInboxStateFile.interruptedMessage
                return Entry(id: id, title: title, message: reason, state: .failed(reason), startedAt: startedAt)
            case .finished:
                return Entry(
                    id: id, title: title, message: message.isEmpty ? "Đã tải xong" : message,
                    fraction: 1, state: .finished, startedAt: startedAt
                )
            case .failed:
                return Entry(id: id, title: title, message: message, state: .failed(message), startedAt: startedAt)
            }
        }
    }

    /// Gọi từ `didSet` của `entries`.
    func entriesDidChange() {
        let snapshot = entries.map { InboxEntry(entry: $0) }
        guard snapshot != savedInboxEntries else { return }
        savedInboxEntries = snapshot
        if snapshot.isEmpty {
            NotificationInboxStateFile.remove(name: Self.inboxFileName)
        } else {
            NotificationInboxStateFile.save(snapshot, name: Self.inboxFileName)
        }
    }

    /// Gọi một lần trong `init`: dựng lại các dòng chưa "Bỏ qua" của phiên trước.
    func restoreInboxEntries() {
        guard let saved = NotificationInboxStateFile.load([InboxEntry].self, name: Self.inboxFileName),
              !saved.isEmpty else { return }
        // Đặt trước khi gán `entries`: `didSet` so với bản này ⇒ chỉ ghi lại khi có dòng "đang chạy" đổi thành lỗi.
        savedInboxEntries = saved
        entries = saved.map(\.restoredEntry)
    }
}
