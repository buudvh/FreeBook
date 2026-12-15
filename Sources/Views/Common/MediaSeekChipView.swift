import SwiftUI

/// Chip một nút của `MediaSeekChipState` ("Đã bỏ qua mở đầu · **Xem lại**"): viên thuốc đen chữ trắng như dòng báo
/// `playbackNotice`, cả viên là một nút (dễ chạm trên khung phim) — chữ của nút đậm hơn. Vị trí do màn chứa quyết định.
struct MediaSeekChipView: View {
    let chip: MediaSeekChip
    /// Định dạng giây của màn đang vẽ (`VideoTimelineRow.format`, `AudioPlayerFormat.time`).
    let timeText: (Double) -> String
    let onAction: () -> Void

    var body: some View {
        let message = chip.message(timeText: timeText)
        Button(action: onAction) {
            HStack(spacing: 6) {
                Text(message)
                    .foregroundStyle(Color.white.opacity(0.85))
                Text("·")
                    .foregroundStyle(Color.white.opacity(0.5))
                Text(chip.actionTitle)
                    .fontWeight(.bold)
                    .foregroundStyle(Color.white)
            }
            .font(.footnote.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(Capsule().fill(Color.black.opacity(0.75)))
            .overlay(Capsule().stroke(Color.white.opacity(0.35), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(message). \(chip.actionTitle)")
    }
}
