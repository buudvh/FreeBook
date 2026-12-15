import Foundation

/// Chip "Tiếp tục từ 12:34 · Xem từ đầu" của màn nghe (`AudioSeekChipBanner`), như màn xem phim: lượt mở album / bài tự
/// tua tới giây đã lưu (`startPoint` → `beginTrackLoad`, > 2 giây) thì hiện vài giây; bấm "Xem từ đầu" ⇒ tua về 0.
///
/// - `beginPlayback` ghi generation của lượt nạp mở (`armResume`); `handleItemStatusChange` báo lúc tua tới giây đã lưu
///   (`resumeDidApply`) ⇒ thử lại bài (`resumePointForReload`) không hiện chip.
/// - `detachCurrentItem` (lượt nạp mới, `stopSession`) xoá chip.
/// - Chỉ màn nghe vẽ chip; ngoài màn nghe không có toast (khác `AudioPlaybackNotice`).
extension AudioPlaybackSession {
    /// `AudioPlaybackSession.swift` đã chạm trần 400 dòng ⇒ giữ ở thuộc tính tĩnh (phiên là singleton `shared` nên vẫn là một
    /// bản cho phiên). View đọc qua tên type, không chạm `shared` (chạm là dựng `AVPlayer`).
    static let seekChip = MediaSeekChipState()

    /// Nút của chip: tua về `targetSeconds` (0). Chỉ tua — đang dừng thì vẫn dừng.
    func performSeekChipAction(_ id: Int) {
        guard let chip = Self.seekChip.take(id) else { return }
        AppLogger.shared.log("⏪ [AudioPlayer] Chip «\(chip.actionTitle)» ⇒ tua về \(Int(chip.targetSeconds))s")
        seek(to: chip.targetSeconds)
    }
}
