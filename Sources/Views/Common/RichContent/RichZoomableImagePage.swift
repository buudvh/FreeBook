import SwiftUI

/// Một trang của trình xem ảnh vuốt ngang (`RichImageViewer`): ảnh bản **đủ cỡ** (`RichImageLoader.fullPixelWidth` — kẹp
/// ở `viewerMaxPixels` ≈ 2,5 × màn), chụm để phóng to (1×–5×), chạm đúp về 1× / 2,5×, kéo để dời khi đang phóng.
///
/// - Cử chỉ kéo chỉ bật khi đang phóng (> 1×) — ở 1× cú vuốt ngang về `TabView` để sang ảnh khác.
/// - Rời trang (`isCurrent` thành `false`) ⇒ về 1×: vuốt quay lại không gặp ảnh còn phóng dở.
struct RichZoomableImagePage: View {
    let entry: RichImageGallery.Entry
    let isCurrent: Bool

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        RichRemoteImage(url: entry.url, headers: entry.headers, placeholderHeight: 240, cornerRadius: 0,
                        maxPixelWidth: RichImageLoader.fullPixelWidth)
            .scaleEffect(scale)
            .offset(offset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .simultaneousGesture(magnification)
            .gesture(drag, including: scale > 1 ? .all : .subviews)
            .onTapGesture(count: 2) {
                withAnimation(.easeOut(duration: 0.2)) {
                    scale = scale > 1 ? 1 : 2.5
                    lastScale = scale
                    if scale == 1 { resetOffset() }
                }
            }
            .onChange(of: isCurrent) { _, current in
                guard !current, scale != 1 else { return }
                scale = 1
                lastScale = 1
                resetOffset()
            }
    }

    private var magnification: some Gesture {
        MagnificationGesture()
            .onChanged { value in scale = min(max(lastScale * value, 1), 5) }
            .onEnded { _ in
                lastScale = scale
                if scale == 1 { resetOffset() }
            }
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = CGSize(width: lastOffset.width + value.translation.width,
                                height: lastOffset.height + value.translation.height)
            }
            .onEnded { _ in lastOffset = offset }
    }

    private func resetOffset() {
        offset = .zero
        lastOffset = .zero
    }
}
