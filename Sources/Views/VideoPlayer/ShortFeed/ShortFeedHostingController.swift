import SwiftUI
import UIKit

/// Vỏ UIKit của feed video ngắn (`ShortFeedPresenter`, `.overFullScreen` — màn bên dưới vẫn sống, như màn xem phim).
///
/// - **Chỉ dọc**, trừ khi màn xem phim (`VideoPlayerHostingController`, mở từ nút ⓘ) đang nằm trên ⇒ nhường hướng cho
///   trình phát (cùng cách `VideoWatchPagePresenter`).
/// - **Theo dõi màn che**: màn nào được present lên feed (màn xem phim, trình duyệt "Mở link lỗi") ⇒ `onCoverBegan`;
///   màn đó rời đi bằng bất kỳ lối nào (đóng, thu nhỏ vào cửa sổ nhỏ / hub) ⇒ `onCoverEnded`. Với `.overFullScreen`
///   feed không nhận `viewWillAppear` khi màn trên đóng ⇒ dò `presentedViewController` theo nhịp ngắn trong lúc bị che.
/// - **Đóng**: feed bị gỡ khỏi chuỗi trình bày (✕, hoặc màn bên dưới đóng kéo theo) ⇒ `onClosed` đúng một lần. Không
///   dựa `onDisappear` của SwiftUI: một màn `.fullScreen` đè lên cũng làm gốc biến mất mà feed vẫn còn.
final class ShortFeedHostingController: UIHostingController<AnyView> {
    var onCoverBegan: (() -> Void)?
    var onCoverEnded: (() -> Void)?
    var onClosed: (() -> Void)?
    /// Người dùng đóng feed (✕, tắt NSFW): có ⇒ feed gỡ **không hiệu ứng** rồi gọi — màn giữ chỗ bên dưới
    /// (`ShortDramaRouteView`) tự đóng bằng hiệu ứng của nó, trông như một lần đóng.
    var onUserClose: (() -> Void)?

    private var coverWatchTimer: Timer?
    private var didClose = false
    private static let coverPollInterval: TimeInterval = 0.4

    deinit {
        // Lưới an toàn: vỏ bị giải phóng mà chưa báo đóng (lối đóng chưa lường) ⇒ vẫn trả cờ phát / khoá màn sáng / phiên
        // âm thanh của feed. UIKit giải phóng VC trên main; lỡ không phải main thì bỏ (không ép vào main actor).
        guard Thread.isMainThread else { return }
        MainActor.assumeIsolated {
            if !didClose { markClosed() }
        }
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        hasVideoPlayerAbove ? VideoOrientationLock.supportedMask : .portrait
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        modalPresentationCapturesStatusBarAppearance = true
    }

    private var hasVideoPlayerAbove: Bool {
        var current = presentedViewController
        while let controller = current {
            if controller is VideoPlayerHostingController, !controller.isBeingDismissed { return true }
            current = controller.presentedViewController
        }
        return false
    }

    // MARK: - Màn che

    override func present(_ viewControllerToPresent: UIViewController, animated flag: Bool, completion: (() -> Void)? = nil) {
        onCoverBegan?()
        super.present(viewControllerToPresent, animated: flag) { [weak self] in
            completion?()
            VideoOrientationLock.refreshSupportedOrientations()
            self?.startCoverWatch()
        }
    }

    private func startCoverWatch() {
        guard coverWatchTimer == nil, !didClose else { return }
        let timer = Timer(timeInterval: Self.coverPollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkCover() }
        }
        RunLoop.main.add(timer, forMode: .common)
        coverWatchTimer = timer
    }

    private func checkCover() {
        if let presented = presentedViewController, !presented.isBeingDismissed { return }
        guard presentedViewController == nil else { return }
        coverWatchTimer?.invalidate()
        coverWatchTimer = nil
        guard !didClose else { return }
        AppLogger.shared.log("▶️ [ShortFeed] Màn che feed đã đóng")
        setNeedsUpdateOfSupportedInterfaceOrientations()
        if VideoOrientationLock.isInterfaceLandscape {
            Self.requestPortrait()
        }
        onCoverEnded?()
    }

    // MARK: - Đóng

    /// Nút ✕: đóng feed (và mọi màn đang nằm trên nó).
    func closeFeed() {
        let afterClose = onUserClose
        onUserClose = nil
        markClosed()
        (presentingViewController ?? self).dismiss(animated: afterClose == nil) {
            afterClose?()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed {
            markClosed()
            return
        }
        // Màn bên dưới đóng kéo theo feed: `isBeingDismissed` không chắc đúng ⇒ xét lại ở lượt main sau.
        // Giữ `self` mạnh: khi feed bị đóng kéo theo, UIKit có thể giải phóng vỏ ngay trong lượt này.
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                guard self.view.window == nil, self.presentingViewController == nil else { return }
                self.markClosed()
            }
        }
    }

    private func markClosed() {
        guard !didClose else { return }
        didClose = true
        coverWatchTimer?.invalidate()
        coverWatchTimer = nil
        onClosed?()
        onClosed = nil
        onUserClose = nil
        onCoverBegan = nil
        onCoverEnded = nil
    }

    /// Feed chỉ dọc: mở / quay về khi giao diện đang ngang ⇒ xin xoay dọc.
    static func requestPortrait() {
        guard let scene = AppMainWindowScene.current() else { return }
        VideoOrientationLock.refreshSupportedOrientations()
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) { error in
            AppLogger.shared.log("❌ [ShortFeed] Không xoay dọc được: \(error.localizedDescription)")
        }
    }
}
