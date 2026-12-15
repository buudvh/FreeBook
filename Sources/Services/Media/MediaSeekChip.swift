import Foundation

/// Một chip có **một nút** trên khung phim / màn nghe (`MediaSeekChipState`), bấm nút ⇒ tua về `targetSeconds`:
/// "Đã bỏ qua mở đầu · Xem lại" (tự bỏ qua `timeSkip` của trình phát phim).
struct MediaSeekChip: Equatable, Identifiable {
    enum Kind: Equatable {
        /// Trình phát phim vừa tự bỏ qua đoạn mở đầu.
        case skippedOpening
        /// Trình phát phim vừa tự tua qua đoạn kết thúc (không có tập / mục kế để tự sang).
        case skippedEnding
    }

    /// Tăng mỗi lần hiện chip mới — nút của chip cũ (đã bị thay) không làm gì.
    let id: Int
    let kind: Kind
    /// Giây tua tới khi bấm nút (đầu đoạn vừa bỏ).
    let targetSeconds: Double

    /// `timeText`: định dạng giây của màn đang vẽ (`VideoTimelineRow.format`, `AudioPlayerFormat.time`).
    func message(timeText: (Double) -> String) -> String {
        switch kind {
        case .skippedOpening: return "Đã bỏ qua mở đầu"
        case .skippedEnding: return "Đã bỏ qua kết thúc"
        }
    }

    var actionTitle: String {
        switch kind {
        case .skippedOpening, .skippedEnding: return "Xem lại"
        }
    }
}
