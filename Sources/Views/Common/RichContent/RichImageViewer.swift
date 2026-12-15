import SwiftUI

/// Trình xem ảnh toàn màn của bài báo / bài diễn đàn: chụm để phóng to (1×–5×), chạm đúp về 1× / 2,5×, nút ✕ đóng. Ảnh tải
/// kèm header của bài, bản **đủ cỡ** (`RichImageLoader.fullPixelWidth` — chỉ kẹp theo trần điểm ảnh / cạnh texture).
struct RichImageViewer: View {
    let url: String
    let headers: [String: String]
    let onClose: () -> Void

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            RichRemoteImage(url: url, headers: headers, placeholderHeight: 240, cornerRadius: 0,
                            maxPixelWidth: RichImageLoader.fullPixelWidth)
                .scaleEffect(scale)
                .offset(offset)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .gesture(magnification.simultaneously(with: drag))
                .onTapGesture(count: 2) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        scale = scale > 1 ? 1 : 2.5
                        lastScale = scale
                        if scale == 1 {
                            offset = .zero
                            lastOffset = .zero
                        }
                    }
                }
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 38, height: 38)
                    .background(Color.white.opacity(0.18), in: Circle())
            }
            .padding(16)
            .accessibilityLabel("Đóng ảnh")
        }
    }

    private var magnification: some Gesture {
        MagnificationGesture()
            .onChanged { value in scale = min(max(lastScale * value, 1), 5) }
            .onEnded { _ in
                lastScale = scale
                if scale == 1 {
                    offset = .zero
                    lastOffset = .zero
                }
            }
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { value in
                guard scale > 1 else { return }
                offset = CGSize(width: lastOffset.width + value.translation.width,
                                height: lastOffset.height + value.translation.height)
            }
            .onEnded { _ in lastOffset = offset }
    }
}
