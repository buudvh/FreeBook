import Foundation

/// Feed video ngắn đang phát (player của trang đang xem chạy hoặc đang chờ đệm giữa lúc phát). Cờ nhẹ như
/// `VideoNativePlaybackFlag` / `AudioPlaybackFlag`: tầng khác hỏi mà không phải biết tới `ShortFeedModel`.
///
/// Chỉ `ShortFeedModel` ghi (đổi trạng thái phát của trang đang xem, đóng feed). Người đọc:
/// `TTSAudioSessionController.deactivateUnlessVideoPlaying` — TTS dừng hẳn mà feed còn phát thì không tắt phiên âm thanh
/// (tắt lúc đó là video của feed câm / dừng).
@MainActor
enum ShortFeedPlaybackFlag {
    private(set) static var isPlaying = false

    static func set(_ playing: Bool) {
        guard isPlaying != playing else { return }
        isPlaying = playing
    }
}
