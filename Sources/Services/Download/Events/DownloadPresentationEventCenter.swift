import Foundation

/// Kênh sự kiện từ phần tải / xuất lên UI (toast, mở share sheet). `AppLaunchRootView` nghe qua `events()`; kênh chịu được
/// màn gốc bị dựng lại (1.3.1293 — xem `PresentationEventChannel`).
public final class DownloadPresentationEventCenter: Sendable {
    public static let shared = DownloadPresentationEventCenter()

    private let channel = PresentationEventChannel<DownloadPresentationEvent>(name: "Download")

    private init() {}

    /// Stream riêng cho một vòng nghe — vòng nghe kết thúc là tự gỡ đăng ký.
    public func events() -> AsyncStream<DownloadPresentationEvent> {
        channel.events()
    }

    public func send(_ event: DownloadPresentationEvent) {
        channel.send(event)
    }
}
