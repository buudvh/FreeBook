import Foundation

/// Kênh sự kiện từ tầng phát media (phim, nhạc) lên UI — cùng khuôn `TTSPresentationEventCenter` /
/// `DownloadPresentationEventCenter`: Services không gọi `ToastManager`, `AppLaunchRootView` (`FreeBookApp.swift`) là
/// subscriber UI duy nhất, nghe qua `events()` (chịu được màn gốc bị dựng lại — 1.3.1293, `PresentationEventChannel`).
/// Không chạm `VideoPlaybackSession` / `AudioPlaybackSession` (chạm là dựng `AVPlayer`).
public final class MediaPresentationEventCenter: Sendable {
    public static let shared = MediaPresentationEventCenter()

    private let channel = PresentationEventChannel<MediaPresentationEvent>(name: "Media")

    private init() {}

    /// Stream riêng cho một vòng nghe — vòng nghe kết thúc là tự gỡ đăng ký.
    public func events() -> AsyncStream<MediaPresentationEvent> {
        channel.events()
    }

    public func send(_ event: MediaPresentationEvent) {
        channel.send(event)
    }
}
