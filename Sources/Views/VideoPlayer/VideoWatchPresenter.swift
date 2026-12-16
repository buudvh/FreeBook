import SwiftData
import SwiftUI
import UIKit

/// Mở **màn xem phim** (`VideoPlayerScreen(watch:onDismiss:)`) từ mọi lối vào phim (Khám phá, Tìm, Thể loại, Đề xuất…)
/// và khi mở lại trình phát từ hub / cửa sổ nhỏ (`VideoPlayerPresenter` chuyển sang đây).
///
/// Trình bày bằng UIKit `.overFullScreen` như `VideoPlayerPresenter` (cùng `VideoPlayerHostingController`, cùng cách tìm
/// VC trên cùng): màn bên dưới vẫn sống, và trình phát **không** nằm trong `NavigationStack` — đẩy một màn khác lên
/// stack (đề xuất, thể loại, đổi nguồn, đổi tab) sẽ làm màn trình phát "biến mất" ⇒ tự thu nhỏ.
///
/// - Phim ngắn nhiều tập: gốc là `VideoWatchHandoffHost` ⇒ màn xem chuyển sang feed dọc tại chỗ (`releaseHost`).
/// - `present`: màn xem đang mở thì đóng nó trước rồi mới mở màn mới — không bao giờ chồng hai màn xem (kể cả lúc màn
///   đang hiện bìa phim B mà hub mở lại phim A đang chạy nền).
/// - Trang phụ của màn xem (thể loại, Xem thêm, Chi tiết của đề xuất) không còn ở đây: từ 1.3.744 là trang toàn màn của
///   `VideoWatchPagePresenter` (đè lên màn xem, hoặc mở sau khi màn đóng và phim vào cửa sổ nhỏ — khi đó màn xem mở lại
///   nằm trên trang; dùng chung `readyTopViewController`).
@MainActor
final class VideoWatchPresenter {
    static let shared = VideoWatchPresenter()

    private weak var hostController: UIViewController?
    /// Màn xem đang hiện trong `fullScreenCover` của router (`VideoWatchRouteView`) — không do presenter này trình bày.
    private weak var coverModel: VideoWatchModel?
    private static let maxRetryCount = 6

    private init() {}

    /// `playlistStart` (phát playlist phim — `PlaylistPlaybackLauncher`): model mở đúng mục đó, phát luôn dù tắt tự phát.
    static func present(
        _ request: VideoWatchRequest,
        modelContainer: ModelContainer,
        animated: Bool = true,
        playlistStart: VideoWatchModel.PlaylistStart? = nil,
        completion: (() -> Void)? = nil
    ) {
        shared.present(
            request, container: modelContainer, animated: animated, playlistStart: playlistStart, retryCount: 0, completion: completion
        )
    }

    /// Mở lại phim đang chạy (hub / cửa sổ nhỏ). Màn xem của router đang hiện bìa phim khác ⇒ đổi chính màn đó sang phim
    /// đang chạy (`replace`), không trình bày thêm một màn chồng lên; còn lại ⇒ `present` (`animated == false` khi cửa sổ
    /// nhỏ đã tự nở lên chỗ khung phim).
    static func presentRunningSession(
        _ launch: BookContentLaunch,
        modelContainer: ModelContainer,
        animated: Bool = true,
        completion: @escaping () -> Void
    ) {
        let request = VideoWatchRequest(launch: launch)
        if let model = shared.coverModel, !model.ownsSession {
            AppLogger.shared.log("🎬 [VideoWatch] Màn xem trong cover đang hiện bìa ⇒ đổi sang phim đang chạy")
            model.replace(with: request)
            completion()
            return
        }
        present(request, modelContainer: modelContainer, animated: animated, completion: completion)
    }

    /// Màn xem do presenter này trình bày đang mở (không tính màn của router). Feed video ngắn tránh mở đè lên nó: nút ⓘ
    /// của feed gọi `present` ⇒ đóng màn xem cũ ⇒ feed nằm trên bị đóng theo (`ContentDetailRouter+ShortFeed`).
    static var hasOpenScreen: Bool {
        guard let host = shared.hostController else { return false }
        return host.presentingViewController != nil && !host.isBeingDismissed
    }

    /// Màn xem đã chuyển sang feed phim ngắn nhiều tập (`VideoWatchHandoffHost`): host còn đứng làm màn giữ chỗ dưới feed
    /// nhưng không còn là "màn xem đang mở" — `present` sau đó (nút ⓘ của feed) không được đóng nó, feed nằm trên sẽ bị
    /// đóng theo.
    static func releaseHost(_ host: UIViewController) {
        guard shared.hostController === host else { return }
        shared.hostController = nil
    }

    /// `VideoPlayerScreen` của router báo hiện / ẩn (chỉ màn không do presenter trình bày).
    static func noteCoverScreen(_ model: VideoWatchModel, isVisible: Bool) {
        if isVisible {
            shared.coverModel = model
        } else if shared.coverModel === model {
            shared.coverModel = nil
        }
    }

    // MARK: - Màn xem

    private func present(
        _ request: VideoWatchRequest,
        container: ModelContainer,
        animated: Bool,
        playlistStart: VideoWatchModel.PlaylistStart?,
        retryCount: Int,
        completion: (() -> Void)?
    ) {
        if let host = hostController, host.presentingViewController != nil, !host.isBeingDismissed {
            host.dismiss(animated: false) {
                MainActor.assumeIsolated {
                    VideoWatchPresenter.shared.present(
                        request, container: container, animated: animated, playlistStart: playlistStart,
                        retryCount: retryCount, completion: completion
                    )
                }
            }
            return
        }
        guard let top = Self.readyTopViewController(retryCount: retryCount, retry: { next in
            VideoWatchPresenter.shared.present(
                request, container: container, animated: animated, playlistStart: playlistStart, retryCount: next, completion: completion
            )
        }, onGiveUp: { completion?() }) else { return }

        let model = VideoWatchModel(request: request, modelContainer: container)
        model.playlistStart = playlistStart
        let host = VideoPlayerHostingController(rootView: AnyView(EmptyView()))
        host.modalPresentationStyle = .overFullScreen
        host.modalPresentationCapturesStatusBarAppearance = true
        // Trong suốt: màn tự vẽ nền đen, nhạt dần khi khung phim co lại (thu nhỏ) để lộ màn bên dưới.
        host.view.backgroundColor = .clear
        // Trình bày bằng UIKit ⇒ không thừa hưởng `.tint` / `.modelContainer` của `MainTabView`: gắn lại cả hai.
        let screen = VideoWatchHandoffHost(model: model, onDismiss: { [weak host] animated in
            // Đóng từ VC đã trình bày host: host đang có sheet / alert con thì `host.dismiss` chỉ đóng con, màn xem kẹt lại
            // (`isLeaving` = true ⇒ mọi nút chết) — vd rời app lúc sheet Thông tin đang mở.
            (host?.presentingViewController ?? host)?.dismiss(animated: animated)
        }, onHandoff: { [weak host] in
            if let host { VideoWatchPresenter.releaseHost(host) }
        })
        .appAccentTint()
        .modelContainer(container)
        host.rootView = AnyView(screen)
        hostController = host
        top.present(host, animated: animated) {
            // Màn xem nằm trên trang chỉ dọc (mở lại từ cửa sổ nhỏ lúc trang thể loại đang hiện) ⇒ báo UIKit hỏi lại hướng
            // được phép, nghiêng máy thật mới xoay ngang được (1.3.781). Không có trang thì giữ như cũ (1.3.782).
            MainActor.assumeIsolated {
                if VideoWatchPagePresenter.hasOpenPage {
                    VideoOrientationLock.refreshSupportedOrientations()
                }
            }
            completion?()
        }
    }

    // MARK: - VC trên cùng

    /// VC trên cùng đang đứng yên; đang chuyển cảnh (màn xem vừa đóng…) ⇒ thử lại sau 0,3 giây, tối đa `maxRetryCount`
    /// lần rồi bỏ (log ❌). Trả `nil` khi đã hẹn thử lại / đã bỏ. Dùng chung với `VideoWatchPagePresenter`.
    static func readyTopViewController(
        retryCount: Int,
        retry: @escaping (Int) -> Void,
        onGiveUp: () -> Void
    ) -> UIViewController? {
        guard let top = VideoPlayerPresenter.findTopViewController() else {
            AppLogger.shared.log("❌ [VideoWatch] Không tìm được màn để trình bày màn xem phim / trang phụ")
            onGiveUp()
            return nil
        }
        guard top.isBeingPresented || top.isBeingDismissed else { return top }
        guard retryCount < maxRetryCount else {
            AppLogger.shared.log("❌ [VideoWatch] Trình bày thất bại: màn trên cùng đang chuyển cảnh quá lâu")
            onGiveUp()
            return nil
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            MainActor.assumeIsolated { retry(retryCount + 1) }
        }
        return nil
    }
}
