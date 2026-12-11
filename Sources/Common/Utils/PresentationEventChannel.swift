import Foundation

/// Kênh sự kiện từ tầng nền lên UI (toast, mở share sheet…) mà **người nghe dựng lại được**.
///
/// ## Vì sao không dùng một `AsyncStream` dùng chung nữa
/// Trước 1.3.1284 mỗi event center giữ **một** `AsyncStream` tạo lúc khởi động, `AppLaunchRootView` lặp `for await` trên
/// nó trong `.task`. Task đang chờ `next()` mà bị huỷ (màn gốc bị dựng lại — iOS ngắt rồi nối lại scene khi app nằm nền
/// lâu, scene phụ của Hình trong hình…) thì `AsyncStream` tự `finish()` **vĩnh viễn**: vòng nghe mới của màn gốc mới nhận
/// `nil` ngay, mọi event sau đó rơi mất tới khi mở lại app. Triệu chứng anh Bửu báo: tải truyện xong không có toast, Trung
/// tâm thông báo cũng không có dòng "Đã xong".
///
/// ## Cách làm
/// - `events()` cấp cho **mỗi** vòng nghe một stream riêng; vòng nghe kết thúc (task bị huỷ) là tự gỡ đăng ký.
/// - Mỗi event chỉ tới **một** người nhận: người đăng ký **sau cùng** còn sống (hai màn gốc cùng nghe thì toast không hiện
///   hai lần, Trung tâm thông báo không ghi hai dòng). Người đó rời đi ⇒ người trước còn sống nhận tiếp.
/// - Chưa có ai nghe (khoảng giữa hai lần dựng màn gốc) ⇒ giữ tối đa `pendingLimit` event, người nghe kế nhận lại theo thứ
///   tự — như stream cũ giữ event phát trước khi `.task` kịp chạy.
public final class PresentationEventChannel<Event: Sendable>: @unchecked Sendable {
    private struct Subscriber {
        let id: UUID
        let continuation: AsyncStream<Event>.Continuation
    }

    /// Tên kênh cho log (`Download`, `TTS`, `Media`).
    private let name: String
    private let pendingLimit = 20
    private let lock = NSLock()
    private var subscribers: [Subscriber] = []
    private var pending: [Event] = []
    /// Số lần đã có người đăng ký — lần thứ hai trở đi nghĩa là màn gốc đã bị dựng lại (ghi log để đối chiếu trên máy).
    private var subscriptionCount = 0

    public init(name: String) {
        self.name = name
    }

    /// Stream riêng cho một vòng nghe — gọi trong `.task { for await event in center.events() { … } }`.
    public func events() -> AsyncStream<Event> {
        let (stream, continuation) = AsyncStream<Event>.makeStream()
        let id = UUID()
        continuation.onTermination = { [weak self] _ in
            self?.removeSubscriber(id)
        }
        lock.lock()
        subscribers.append(Subscriber(id: id, continuation: continuation))
        subscriptionCount += 1
        let queued = pending
        pending.removeAll()
        let listenerCount = subscribers.count
        let isResubscription = subscriptionCount > 1
        lock.unlock()

        for event in queued {
            continuation.yield(event)
        }
        if isResubscription || !queued.isEmpty {
            AppLogger.shared.log("📣 [PresentationEvents] \(name): người nghe mới (đang nghe \(listenerCount)), chuyển \(queued.count) event đang chờ")
        }
        return stream
    }

    public func send(_ event: Event) {
        while true {
            lock.lock()
            guard let receiver = subscribers.last else {
                if pending.count >= pendingLimit { pending.removeFirst() }
                pending.append(event)
                lock.unlock()
                return
            }
            lock.unlock()
            // Người nhận vừa rời đi giữa chừng ⇒ gỡ rồi thử người kế, không để event rơi mất.
            guard case .terminated = receiver.continuation.yield(event) else { return }
            removeSubscriber(receiver.id)
        }
    }

    private func removeSubscriber(_ id: UUID) {
        lock.lock()
        subscribers.removeAll { $0.id == id }
        lock.unlock()
    }
}
