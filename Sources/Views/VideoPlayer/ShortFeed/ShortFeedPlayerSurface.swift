import SwiftUI
import UIKit

/// Gắn view hình của một trình phát feed (`ShortFeedPlayerSlot.layerView`) vào trang. View hình thuộc **slot** (sống
/// theo slot, không theo trang): trang dựng lại hay slot đổi (phương án dự phòng) thì chỉ gỡ / gắn lại view, không tạo
/// `AVPlayerLayer` mới. Không nhận chạm — cử chỉ của trang nằm ở SwiftUI.
struct ShortFeedPlayerSurface: UIViewRepresentable {
    let layerView: VideoPlayerLayerView

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .clear
        container.clipsToBounds = true
        container.isUserInteractionEnabled = false
        attach(to: container)
        return container
    }

    func updateUIView(_ container: UIView, context: Context) {
        guard layerView.superview !== container else { return }
        attach(to: container)
    }

    static func dismantleUIView(_ container: UIView, coordinator: ()) {
        // Chỉ gỡ view còn nằm trong khung này (view hình có thể đã sang khung của trang dựng lại).
        for subview in container.subviews {
            subview.removeFromSuperview()
        }
    }

    private func attach(to container: UIView) {
        for subview in container.subviews where subview !== layerView {
            subview.removeFromSuperview()
        }
        layerView.removeFromSuperview()
        layerView.frame = container.bounds
        layerView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        container.addSubview(layerView)
    }
}
