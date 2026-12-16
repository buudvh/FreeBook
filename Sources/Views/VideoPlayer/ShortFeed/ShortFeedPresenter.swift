import SwiftData
import SwiftUI
import UIKit

/// Mở feed video ngắn dọc (reels) toàn màn từ màn danh sách / khám phá / tìm kiếm (hợp đồng "Short video feed").
///
/// UIKit `.overFullScreen` trên màn trên cùng (như `VideoWatchPresenter`): màn bên dưới vẫn sống — mở feed từ một trang
/// đè lên màn xem phim không làm màn xem "biến mất" rồi tự thu nhỏ. Gốc tô đen kín nên trông như toàn màn. Trình bày
/// bằng UIKit ⇒ gắn lại màu nhấn + `modelContainer`.
///
/// - Mỗi lúc chỉ một feed: đang mở mà có lượt mở mới ⇒ bỏ qua (log, `onGiveUp`).
/// - Màn trên cùng đang chuyển cảnh ⇒ thử lại sau 0,3 s, tối đa 6 lần (khuôn `ForumNewsReaderPresenter`).
/// - Phim ngắn nhiều tập (`ShortDramaFeedSource`): feed trình bày đè lên màn giữ chỗ `ShortDramaRouteView` (trong cover
///   của router hoặc trong màn xem phim đã chuyển) ⇒ `onUserClose` đóng nốt màn giữ chỗ sau khi feed đã gỡ.
@MainActor
enum ShortFeedPresenter {
    private static let maxRetryCount = 6
    private static weak var currentHost: ShortFeedHostingController?

    /// Đang có feed mở (kể cả đang bị màn xem phim của nút ⓘ che) — màn xem phim không chuyển ngược sang feed lúc này.
    static var hasOpenFeed: Bool {
        guard let host = currentHost else { return false }
        return host.presentingViewController != nil && !host.isBeingDismissed
    }

    /// Lối mở chuẩn (P4–P5): `launch` dựng bằng `ShortFeedLaunch.list` / `.explore` / `.single`.
    static func present(_ launch: ShortFeedLaunch, modelContainer: ModelContainer) {
        present(
            source: ShortFeedItemsSource(launch: launch),
            entries: launch.entries,
            startId: launch.startId,
            modelContainer: modelContainer
        )
    }

    /// Lối mở cho nguồn feed tự dựng (phim ngắn nhiều tập — `ShortDramaFeedSource.prepare`).
    /// - `startsPaused`: mở dừng sẵn (lượt mở lại lúc khởi động).
    /// - `onUserClose`: người dùng đóng feed (✕, tắt NSFW) — gọi sau khi feed đã gỡ khỏi màn (không hiệu ứng).
    /// - `onGiveUp`: không trình bày được (feed khác đang mở, màn trên cùng chuyển cảnh quá lâu, không có màn).
    static func present(
        source: any ShortFeedSource,
        entries: [ShortFeedEntry],
        startId: String,
        modelContainer: ModelContainer,
        startsPaused: Bool = false,
        onUserClose: (() -> Void)? = nil,
        onGiveUp: (() -> Void)? = nil,
        retryCount: Int = 0
    ) {
        guard !entries.isEmpty else {
            AppLogger.shared.log("❌ [ShortFeed] Không có video nào để mở feed")
            onGiveUp?()
            return
        }
        if hasOpenFeed {
            AppLogger.shared.log("⚠️ [ShortFeed] Feed đang mở ⇒ bỏ qua lượt mở mới")
            onGiveUp?()
            return
        }
        guard let top = VideoPlayerPresenter.findTopViewController() else {
            AppLogger.shared.log("❌ [ShortFeed] Không tìm được màn để trình bày feed")
            onGiveUp?()
            return
        }
        if top.isBeingPresented || top.isBeingDismissed {
            guard retryCount < maxRetryCount else {
                AppLogger.shared.log("❌ [ShortFeed] Trình bày feed thất bại: màn trên cùng đang chuyển cảnh quá lâu")
                onGiveUp?()
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                MainActor.assumeIsolated {
                    present(
                        source: source, entries: entries, startId: startId, modelContainer: modelContainer,
                        startsPaused: startsPaused, onUserClose: onUserClose, onGiveUp: onGiveUp, retryCount: retryCount + 1
                    )
                }
            }
            return
        }

        let model = ShortFeedModel(source: source, entries: entries, startId: startId)
        model.startsPaused = startsPaused
        let host = ShortFeedHostingController(rootView: AnyView(EmptyView()))
        host.modalPresentationStyle = .overFullScreen
        host.onCoverBegan = { [weak model] in model?.coverBegan() }
        host.onCoverEnded = { [weak model] in model?.coverEnded() }
        host.onClosed = { [weak model] in model?.shutdown() }
        host.onUserClose = onUserClose
        host.rootView = AnyView(
            ShortFeedScreen(model: model, onClose: { [weak host] in host?.closeFeed() })
                .appAccentTint()
                .modelContainer(modelContainer)
        )
        currentHost = host
        AppLogger.shared.log("🎞️ [ShortFeed] Mở feed (tiện ích=\(source.packageId), \(entries.count) video\(startsPaused ? ", dừng sẵn" : ""))")
        if VideoOrientationLock.isInterfaceLandscape {
            ShortFeedHostingController.requestPortrait()
        }
        top.present(host, animated: true) {
            VideoOrientationLock.refreshSupportedOrientations()
        }
    }
}
