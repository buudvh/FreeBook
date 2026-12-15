import Combine
import Foundation

/// Trạng thái phụ của **hẹn giờ tắt TTS** mà extension không giữ được (Swift cấm thuộc tính lưu trong extension):
/// `TTSManager` giữ **một** thể hiện (`sleepTimerState`), mọi logic nằm ở `TTSManager+SleepTimer` (chọn / đếm chương /
/// lưu) và `TTSManager+SleepFade` (nhỏ dần trước khi dừng).
///
/// Không SwiftUI, không `ToastManager`. Chỉ dùng trên main (cùng `TTSManager`).
@MainActor
final class TTSSleepTimerState {
    // MARK: - Nhỏ dần (`TTSManager+SleepFade`)

    /// Hệ số âm lượng đang áp lên trình phát (1 = bình thường, 0 = im). Trình phát tạo mới giữa lúc nhỏ dần nhận đúng hệ số
    /// này (`NghiAudioPlayerQueue.fadeVolume`, trình phát online ở `playAudioData`), Siri nhận ở câu kế.
    var fadeGain: Float = 1
    /// Độ dài vùng nhỏ dần (giây) của lượt nhỏ dần đang chạy — hẹn theo phút: luôn 20; hẹn theo chương: `min(20, thời
    /// lượng còn lại ước được)` chốt **một lần** lúc bắt đầu nhỏ dần (để hệ số không nhảy theo mỗi lần ước lại).
    var fadeWindowSeconds: Double?
    /// Lượt nhỏ dần đang chạy (phiên + chương với hẹn theo chương, "phút" với hẹn theo phút) — đổi lượt ⇒ tính lại từ 1.
    var fadeEpisodeKey: String?
    /// Chunk đọc ở lần tính gần nhất — hẹn theo chương lùi về chunk trước (tua lùi) ⇒ tính lại từ 1 thay vì giữ mức đã hạ.
    /// Hẹn theo phút không xét (sang chương kế chỉ số về 0 mà thời gian vẫn chạy).
    var fadeLastChunkIndex = -1
    /// Nhịp 0,25 s chỉ chạy trong vùng nhỏ dần.
    var fadeTicker: Timer?
    /// Mốc `systemUptime` của nhịp đếm phút gần nhất — tính số giây lẻ còn lại giữa hai nhịp 1 s.
    var lastMinuteTickUptime: TimeInterval = 0
    /// Nghe `$isPlaying` để tạm dừng / phát tiếp giữa lúc nhỏ dần thì tính lại ngay (cài lười ở lần tính đầu).
    var playStateObserver: AnyCancellable?

    // MARK: - Đếm chương (`TTSManager+SleepTimer`)

    /// "Phiên#chương" vừa bị hẹn giờ theo chương dừng ở cuối. Phát tiếp (cùng phiên) thì TTS đọc lại chunk cuối của chương
    /// đó rồi lại tới cuối chương — lần tới cuối đó **không** tính là hết thêm một chương (không thì "Hết chương" dừng lại
    /// ngay, "Hết N chương" thiếu một chương). Dùng một lần rồi bỏ.
    var chapterStopMark: String?
}
