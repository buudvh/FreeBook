import AVKit
import SwiftUI

/// Trình phát `<video>` / `<audio>` trong bài (mockup F3 / F5: ô poster + ▶): `AVPlayerViewController` toàn màn, gửi kèm
/// header của bài (`AVURLAssetHTTPHeaderFieldsKey`, cùng cách `HLSPlaylistResourceLoader`). Không đi qua phiên phim của app
/// (`VideoPlaybackSession`): đóng là dừng.
struct RichMediaPlayerView: UIViewControllerRepresentable {
    let url: String
    let headers: [String: String]

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        if let target = URL(string: url) {
            var options: [String: Any] = [:]
            if !headers.isEmpty { options["AVURLAssetHTTPHeaderFieldsKey"] = headers }
            let asset = AVURLAsset(url: target, options: options)
            let player = AVPlayer(playerItem: AVPlayerItem(asset: asset))
            controller.player = player
            player.play()
        }
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: AVPlayerViewController, coordinator: ()) {
        controller.player?.pause()
        controller.player = nil
    }
}
