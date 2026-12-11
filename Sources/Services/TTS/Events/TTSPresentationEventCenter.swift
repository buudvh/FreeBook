import Foundation

/// Kênh sự kiện từ TTS lên UI (toast). `AppLaunchRootView` nghe qua `events()`; kênh chịu được màn gốc bị dựng lại
/// (1.3.1284 — xem `PresentationEventChannel`).
public final class TTSPresentationEventCenter: Sendable {
    public static let shared = TTSPresentationEventCenter()

    private let channel = PresentationEventChannel<TTSPresentationEvent>(name: "TTS")

    private init() {}

    /// Stream riêng cho một vòng nghe — vòng nghe kết thúc là tự gỡ đăng ký.
    public func events() -> AsyncStream<TTSPresentationEvent> {
        channel.events()
    }

    public func send(_ event: TTSPresentationEvent) {
        channel.send(event)
    }
}
