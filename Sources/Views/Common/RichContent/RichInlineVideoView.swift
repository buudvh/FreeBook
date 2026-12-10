import AVKit
import SwiftUI
import UIKit

/// `<video>` trong bài báo / bài diễn đàn **phát tại chỗ** (1.3.1275, anh Bửu: "Sửa video trong diễn đàn cho phép xem tại chỗ
/// luôn, người dùng cần full màn hình thì bấm vào xem"): ô poster + ▶ ⇒ chạm ⇒ `AVPlayerViewController` nhúng ngay trong bài,
/// nút điều khiển của hệ thống — nút phóng to của nó mở toàn màn. Trước đó chạm ▶ luôn mở toàn màn (`RichMediaPlayerView`,
/// nay chỉ còn cho `<audio>`).
///
/// - Player chỉ tạo khi bấm (chủ đề dài nhiều video); mỗi lúc **một** video (`RichInlinePlaybackCenter`) — bấm video khác thì
///   video này dừng, về poster. Hàng bị `LazyVStack` gỡ khi cuộn xa ⇒ `dismantleUIViewController` dừng và nhả player.
/// - Không PiP (PiP hệ thống đã bỏ từ 1.3.751), không giành màn khoá (`updatesNowPlayingInfoCenter = false`), không đi phiên
///   phim của app (`VideoPlaybackSession`).
/// - Khung theo tỉ lệ poster (kẹp 4:5 … 2:1; chưa có poster ⇒ 16:9) để bấm ▶ không đổi chiều cao bài.
struct RichInlineVideoView: View {
    let src: String
    let poster: String
    let headers: [String: String]

    @State private var id = UUID()
    @State private var player: AVPlayer?
    @State private var posterImage: UIImage?

    var body: some View {
        ZStack {
            Color.black
            if let player {
                PlayerController(player: player)
            } else {
                Button(action: start) {
                    ZStack {
                        if let posterImage {
                            Image(uiImage: posterImage)
                                .resizable()
                                .scaledToFit()
                        }
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 48))
                            .foregroundColor(.white.opacity(0.9))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Phát video")
            }
        }
        .aspectRatio(Self.aspectRatio(of: posterImage), contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .task(id: poster) { await loadPoster() }
        .onChange(of: RichInlinePlaybackCenter.shared.activeID) { _, active in
            if active != id { stop() }
        }
    }

    @MainActor
    private func start() {
        guard player == nil, let created = RichMediaPlayerView.makePlayer(url: src, headers: headers) else { return }
        RichInlinePlaybackCenter.shared.activate(id)
        player = created
        created.play()
    }

    @MainActor
    private func stop() {
        guard let player else { return }
        player.pause()
        self.player = nil
    }

    @MainActor
    private func loadPoster() async {
        guard !poster.isEmpty else { return }
        if let cached = RichImageCache.shared.image(for: poster) {
            posterImage = cached
            return
        }
        posterImage = await RichImageCache.shared.load(url: poster, headers: headers)
    }

    private static func aspectRatio(of image: UIImage?) -> CGFloat {
        guard let size = image?.size, size.width > 0, size.height > 0 else { return 16.0 / 9.0 }
        return min(max(size.width / size.height, 0.8), 2)
    }

    /// `AVPlayerViewController` nhúng trong bài (nút điều khiển + nút toàn màn của hệ thống).
    private struct PlayerController: UIViewControllerRepresentable {
        let player: AVPlayer

        func makeUIViewController(context: Context) -> AVPlayerViewController {
            let controller = AVPlayerViewController()
            controller.player = player
            controller.allowsPictureInPicturePlayback = false
            controller.updatesNowPlayingInfoCenter = false
            controller.entersFullScreenWhenPlaybackBegins = false
            controller.exitsFullScreenWhenPlaybackEnds = true
            controller.videoGravity = .resizeAspect
            controller.view.backgroundColor = .black
            return controller
        }

        func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
            if controller.player !== player { controller.player = player }
        }

        static func dismantleUIViewController(_ controller: AVPlayerViewController, coordinator: ()) {
            controller.player?.pause()
            controller.player = nil
        }
    }
}
