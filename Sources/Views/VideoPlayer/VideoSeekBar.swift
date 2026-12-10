import SwiftUI

/// Thanh tua: nền, phần đã đệm, phần đã xem và núm kéo. Kéo được ở cả chiều dài (chạm là nhảy tới vị trí đó).
/// Giá trị 0…1; màn cha quy đổi sang giây và tự xem trước khi đang kéo.
struct VideoSeekBar: View {
    let progress: Double
    let buffered: Double
    let isEnabled: Bool
    let onScrubBegan: () -> Void
    let onScrubChanged: (Double) -> Void
    let onScrubEnded: () -> Void
    /// Thanh nằm trong bài đang cuộn (video phát tại chỗ của diễn đàn / bài báo, 1.3.1282): kéo chạy **song song** với cuộn,
    /// chỉ tua khi kéo ngang (dọc là cuộn bài, không tua); chạm vẫn nhảy tới chỗ chạm. Mặc định giữ kiểu trình phát phim.
    var yieldsVerticalDrag = false

    @State private var isDragging = false
    /// Điểm bắt đầu của lượt kéo đã bỏ vì đi dọc (chỉ khi `yieldsVerticalDrag`) — so theo điểm bắt đầu nên lượt bị huỷ giữa
    /// chừng (không có `onEnded`) không làm kẹt lượt sau.
    @State private var ignoredDragStart: CGPoint?

    var body: some View {
        GeometryReader { geometry in
            let width = max(geometry.size.width, 1)
            let played = width * clamp(progress)
            let knob: CGFloat = isDragging ? 16 : 12
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.25))
                    .frame(height: 3)
                Capsule()
                    .fill(Color.white.opacity(0.5))
                    .frame(width: width * clamp(buffered), height: 3)
                // Trắng cố định: trình phát luôn tông trắng trên nền đen, không theo màu nhấn.
                Capsule()
                    .fill(Color.white)
                    .frame(width: played, height: 3)
                if isEnabled {
                    Circle()
                        .fill(Color.white)
                        .frame(width: knob, height: knob)
                        .offset(x: min(max(played - knob / 2, 0), width - knob))
                }
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .modifier(SeekGestures(yieldsVerticalDrag: yieldsVerticalDrag, drag: drag(width: width)) { location in
                guard isEnabled else { return }
                onScrubBegan()
                onScrubChanged(clamp(location.x / width))
                onScrubEnded()
            })
        }
        .frame(height: 28)
        .accessibilityElement()
        .accessibilityLabel("Thanh tua")
        .accessibilityValue("\(Int(clamp(progress) * 100)) phần trăm")
    }

    private func drag(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: yieldsVerticalDrag ? 6 : 0)
            .onChanged { value in
                guard isEnabled, value.startLocation != ignoredDragStart else { return }
                if !isDragging {
                    if yieldsVerticalDrag, abs(value.translation.height) > abs(value.translation.width) {
                        ignoredDragStart = value.startLocation
                        return
                    }
                    isDragging = true
                    onScrubBegan()
                }
                onScrubChanged(clamp(value.location.x / width))
            }
            .onEnded { _ in
                ignoredDragStart = nil
                guard isDragging else { return }
                isDragging = false
                onScrubEnded()
            }
    }

    /// Trình phát phim: kéo giành chạm (`gesture`, khoảng 0 — chạm là tua). Trong bài cuộn: kéo song song với cuộn + chạm tua.
    private struct SeekGestures<Drag: Gesture>: ViewModifier {
        let yieldsVerticalDrag: Bool
        let drag: Drag
        let onTap: (CGPoint) -> Void

        @ViewBuilder
        func body(content: Content) -> some View {
            if yieldsVerticalDrag {
                content
                    .onTapGesture(coordinateSpace: .local, perform: onTap)
                    .simultaneousGesture(drag)
            } else {
                content.gesture(drag)
            }
        }
    }

    private func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }
}
