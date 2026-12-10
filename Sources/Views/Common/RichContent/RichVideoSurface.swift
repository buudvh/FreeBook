import AVFoundation
import SwiftUI

/// Khung hình của video bài diễn đàn / bài báo: `VideoPlayerLayerView` (layer `AVPlayerLayer`, không nhận chạm — cử chỉ do
/// lớp phía trên lo) gắn `player` lúc dựng, gỡ lúc view bị bỏ ⇒ khung thu về / phóng to gắn layer mới (chỉ layer tạo sau
/// cùng của một `AVPlayer` có hình — `RichVideoPlayback`).
struct RichVideoSurface: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> VideoPlayerLayerView {
        let view = VideoPlayerLayerView()
        view.playerLayer.player = player
        return view
    }

    func updateUIView(_ view: VideoPlayerLayerView, context: Context) {
        if view.playerLayer.player !== player {
            view.playerLayer.player = player
        }
    }

    static func dismantleUIView(_ view: VideoPlayerLayerView, coordinator: ()) {
        view.playerLayer.player = nil
    }
}
