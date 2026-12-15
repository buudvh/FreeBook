import Foundation

/// Một chip có **một nút** trên khung phim / màn nghe (`MediaSeekChipState`), bấm nút ⇒ tua về `targetSeconds`:
/// - "Đã bỏ qua mở đầu · Xem lại" (tự bỏ qua `timeSkip` của trình phát phim);
/// - "Tiếp tục từ 12:34 · Xem từ đầu" (mở lại phim / bài mà app tự tua tới giây đã lưu).
struct MediaSeekChip: Equatable, Identifiable {
    enum Kind: Equatable {
        /// Trình phát phim vừa tự bỏ qua đoạn mở đầu.
        case skippedOpening
        /// Trình phát phim vừa tự tua qua đoạn kết thúc (không có tập / mục kế để tự sang).
        case skippedEnding
        /// Lượt mở vừa tự tua tới giây đã lưu.
        case resumed(seconds: Int)
    }

    /// Tăng mỗi lần hiện chip mới — nút của chip cũ (đã bị thay) không làm gì.
    let id: Int
    let kind: Kind
    /// Giây tua tới khi bấm nút (đầu đoạn vừa bỏ; 0 với "Xem từ đầu").
    let targetSeconds: Double

    /// `timeText`: định dạng giây của màn đang vẽ (`VideoTimelineRow.format`, `AudioPlayerFormat.time`).
    func message(timeText: (Double) -> String) -> String {
        switch kind {
        case .skippedOpening: return "Đã bỏ qua mở đầu"
        case .skippedEnding: return "Đã bỏ qua kết thúc"
        case .resumed(let seconds): return "Tiếp tục từ \(timeText(Double(seconds)))"
        }
    }

    var actionTitle: String {
        switch kind {
        case .skippedOpening, .skippedEnding: return "Xem lại"
        case .resumed: return "Xem từ đầu"
        }
    }
}
