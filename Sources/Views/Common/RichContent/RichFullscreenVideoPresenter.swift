import SwiftUI
import UIKit

/// Mở / đóng màn toàn màn của video bài diễn đàn / bài báo (1.3.1276). UIKit `.overFullScreen` trên màn trên cùng
/// (khuôn `VideoPlayerPresenter`): màn đọc bên dưới **vẫn sống** (không chạy `onDisappear`, không mất vị trí đọc), hàng của
/// video có thể bị `LazyVStack` gỡ khi màn xoay ngang — bản phát nằm ở `RichInlinePlaybackCenter` nên phát tiếp.
///
/// - Mở: video ngang (rộng > cao) hoặc chưa biết khung ⇒ xoay ngang ngay như nút Toàn màn của trình phát phim; video dọc /
///   vuông ⇒ toàn màn dọc. Nút Xoay đổi tiếp.
/// - Đóng (⌄ / Thoát toàn màn): trả màn về dọc (`VideoOrientationLock.resetForExit`), khung tại chỗ gắn lại hình và phát tiếp;
///   chờ 1 giây cho màn đọc xoay về dựng lại hàng — không còn khung nào của video hiện ⇒ dừng hẳn.
@MainActor
enum RichFullscreenVideoPresenter {
    /// Host cho xoay theo trình phát (`VideoOrientationLock.supportedMask`), ẩn vạch home.
    final class HostingController: UIHostingController<AnyView> {
        override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
            VideoOrientationLock.supportedMask
        }

        override var prefersHomeIndicatorAutoHidden: Bool { true }
    }

    static func present(_ playback: RichVideoPlayback) {
        guard !playback.isFullscreen, !playback.isStopped else { return }
        guard let top = VideoPlayerPresenter.findTopViewController(), !top.isBeingPresented, !top.isBeingDismissed else {
            AppLogger.shared.log("❌ [RichVideo] Không mở được toàn màn: không có màn để trình bày")
            return
        }
        playback.isFullscreen = true
        let host = HostingController(rootView: AnyView(EmptyView()))
        host.modalPresentationStyle = .overFullScreen
        host.modalPresentationCapturesStatusBarAppearance = true
        host.view.backgroundColor = .black
        host.rootView = AnyView(
            RichFullscreenVideoView(playback: playback, onClose: { [weak host] in
                close(host: host, playback: playback)
            })
            .appAccentTint()
        )
        let size = playback.videoSize
        let isPortraitVideo = size.width > 0 && size.height > 0 && size.width <= size.height
        AppLogger.shared.log("🎬 [RichVideo] Toàn màn: khung \(Int(size.width))x\(Int(size.height)) ⇒ \(isPortraitVideo ? "dọc" : "xoay ngang")")
        top.present(host, animated: true) {
            VideoOrientationLock.refreshSupportedOrientations()
            if !isPortraitVideo {
                VideoOrientationLock.rotate(toLandscape: true)
            }
        }
    }

    private static func close(host: UIViewController?, playback: RichVideoPlayback) {
        guard let host, host.presentingViewController != nil, !host.isBeingDismissed else { return }
        host.dismiss(animated: true) {
            playback.isFullscreen = false
            VideoOrientationLock.resetForExit()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                MainActor.assumeIsolated {
                    RichInlinePlaybackCenter.shared.releaseIfNoInlineView(playback)
                }
            }
        }
    }
}
