import AVKit
import SwiftUI

/// Trình phát `<audio>` trong bài (video phát tại chỗ từ 1.3.1275 — `RichInlineVideoView`): `AVPlayerViewController` toàn màn, gửi kèm
/// header của bài (`AVURLAssetHTTPHeaderFieldsKey`, cùng cách `HLSPlaylistResourceLoader`). Không đi qua phiên phim của app
/// (`VideoPlaybackSession`): đóng là dừng.
struct RichMediaPlayerView: UIViewControllerRepresentable {
    let url: String
    let headers: [String: String]

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        if let player = Self.makePlayer(url: url, headers: headers) {
            controller.player = player
            player.play()
        }
        return controller
    }

    /// `AVPlayer` của media trong bài, gửi kèm header của bài — dùng chung với video phát tại chỗ / toàn màn (`RichVideoPlayback`).
    static func makePlayer(url: String, headers: [String: String]) -> AVPlayer? {
        guard let target = URL(string: url) else { return nil }
        var options: [String: Any] = [:]
        if !headers.isEmpty { options["AVURLAssetHTTPHeaderFieldsKey"] = headers }
        return AVPlayer(playerItem: AVPlayerItem(asset: AVURLAsset(url: target, options: options)))
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: AVPlayerViewController, coordinator: ()) {
        controller.player?.pause()
        controller.player = nil
    }
}
