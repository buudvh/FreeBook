import Foundation

/// Trạng thái phụ của **hẹn giờ tắt TTS** mà extension không giữ được (Swift cấm thuộc tính lưu trong extension):
/// `TTSManager` giữ **một** thể hiện (`sleepTimerState`), mọi logic nằm ở `TTSManager+SleepTimer` (chọn / đếm chương /
/// lưu). Phần nhỏ dần trước khi dừng (2026-12-15) đã gỡ ở 2026-12-16 — đến giờ là dừng ngay.
///
/// Không SwiftUI, không `ToastManager`. Chỉ dùng trên main (cùng `TTSManager`).
@MainActor
final class TTSSleepTimerState {
    // MARK: - Đếm chương (`TTSManager+SleepTimer`)

    /// "Phiên#chương" vừa bị hẹn giờ theo chương dừng ở cuối. Phát tiếp (cùng phiên) thì TTS đọc lại chunk cuối của chương
    /// đó rồi lại tới cuối chương — lần tới cuối đó **không** tính là hết thêm một chương (không thì "Hết chương" dừng lại
    /// ngay, "Hết N chương" thiếu một chương). Dùng một lần rồi bỏ.
    var chapterStopMark: String?
}
