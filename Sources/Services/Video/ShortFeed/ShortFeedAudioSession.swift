import AVFoundation
import Foundation

/// `AVAudioSession` của feed video ngắn — **không** đụng `MPNowPlayingInfoCenter` / `MPRemoteCommandCenter` (feed không có
/// màn khoá, không phát nền, không PiP — anh Bửu chốt 16/12).
///
/// `claim(muted:)` gọi **mỗi lần** trang đang xem bắt đầu / tiếp tục phát (chạm phát, hết bị che, quay lại app, bật tiếng):
/// - Phim thường (màn xem / cửa sổ nhỏ / hub) nhường qua `VideoNowPlayingCoordinator.yieldToOtherMedia` — chỉ tạm dừng,
///   cửa sổ nhỏ để nguyên (anh chốt); phim thường đang tắt tiếng thì nó tự phát tiếp.
/// - Feed tắt tiếng ⇒ không dừng TTS / nhạc, không đổi phiên (như phim tắt tiếng của trình phát thường).
/// - Còn lại: TTS tạm dừng (`TTSManager.pause`, như trình phát phim), nhạc nhường (`AudioNowPlayingCoordinator.yieldToOtherMedia`),
///   rồi `.playback` / `.moviePlayback` + `setActive(true)`.
///
/// `release()` lúc đóng feed: chỉ tắt phiên nếu chính feed đã bật và TTS / nhạc / phim native đều không phát.
@MainActor
final class ShortFeedAudioSession {
    private var didActivate = false

    func claim(muted: Bool) {
        VideoNowPlayingCoordinator.shared.yieldToOtherMedia()
        // Như phim tắt tiếng của trình phát thường: không dừng TTS / nhạc, không đổi phiên (âm thanh app khác phát tiếp).
        // Bật tiếng ⇒ `ShortFeedModel.toggleMute` gọi lại `claim(muted: false)`.
        guard !muted else { return }
        let tts = TTSManager.shared
        if tts.isPlaying {
            AppLogger.shared.log("⏸️ [ShortFeed] TTS đang đọc ⇒ tạm dừng để phát feed")
            tts.pause()
        }
        AudioNowPlayingCoordinator.shared.yieldToOtherMedia()
        let session = AVAudioSession.sharedInstance()
        do {
            if session.category != .playback || session.mode != .moviePlayback {
                try session.setCategory(.playback, mode: .moviePlayback)
            }
            try session.setActive(true)
            didActivate = true
        } catch {
            AppLogger.shared.log("❌ [ShortFeed] Không cấu hình được AVAudioSession: \(error.localizedDescription)")
        }
    }

    func release() {
        guard didActivate else { return }
        didActivate = false
        guard !TTSManager.shared.isPlaying, !AudioPlaybackFlag.isPlaying, !VideoNativePlaybackFlag.isPlaying else { return }
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            AppLogger.shared.log("❌ [ShortFeed] Không tắt được AVAudioSession: \(error.localizedDescription)")
        }
    }
}
