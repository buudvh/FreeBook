import SwiftUI

/// Chip "Tiếp tục từ 12:34 · Xem từ đầu" của màn nghe (`AudioPlaybackSession.seekChip`, `+SeekChip`), đứng ngay dưới dải
/// báo `AudioPlaybackNoticeBanner` ở đầu vùng trang. Tách view riêng để chỉ chip vẽ lại khi chip đổi, không cả màn nghe.
/// Đọc chip qua tên type (không chạm `AudioPlaybackSession.shared`); chỉ lúc bấm mới gọi phiên (màn nghe đang mở nên
/// phiên đã có).
struct AudioSeekChipBanner: View {
    var body: some View {
        let state = AudioPlaybackSession.seekChip
        ZStack {
            if let chip = state.chip {
                MediaSeekChipView(chip: chip, timeText: AudioPlayerFormat.time) {
                    AudioPlaybackSession.shared.performSeekChipAction(chip.id)
                }
                .padding(.horizontal, 16)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: state.chip)
    }
}
