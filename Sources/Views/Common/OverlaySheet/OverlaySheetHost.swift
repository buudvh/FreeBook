import SwiftUI

/// Chỗ giữ sheet của `OverlaySheetPresenter`: view 1×1 trong `OverlaySheetWindow`, không nhận chạm (khuôn
/// `MediaDiscSheetHost` / `FloatingHubSheetHost`). Sheet là VC trình bày riêng nên vẫn nhận chạm bình thường. Sheet **đo
/// trước** (1.3.1193, `.premeasuredSheet`) — trượt lên đúng chiều cao ngay lần đầu.
struct OverlaySheetHost: View {
    @ObservedObject private var presenter = OverlaySheetPresenter.shared

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .premeasuredSheet(
                item: $presenter.request,
                key: { $0.key },
                onDismiss: { presenter.didDismiss() },
                background: { DrawerGlassSheetBackground() },
                content: { request in request.content }
            )
    }
}
