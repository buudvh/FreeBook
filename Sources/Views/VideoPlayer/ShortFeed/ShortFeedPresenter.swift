import SwiftData
import SwiftUI
import UIKit

/// Mở feed video ngắn dọc (reels) toàn màn từ màn danh sách / khám phá / tìm kiếm (hợp đồng "Short video feed").
///
/// UIKit `.overFullScreen` trên màn trên cùng (như `VideoWatchPresenter`): màn bên dưới vẫn sống — mở feed từ một trang
/// đè lên màn xem phim không làm màn xem "biến mất" rồi tự thu nhỏ. Gốc tô đen kín nên trông như toàn màn. Trình bày
/// bằng UIKit ⇒ gắn lại màu nhấn + `modelContainer`.
///
/// - Mỗi lúc chỉ một feed: đang mở mà có lượt mở mới ⇒ bỏ qua (log).
/// - Màn trên cùng đang chuyển cảnh ⇒ thử lại sau 0,3 s, tối đa 6 lần (khuôn `ForumNewsReaderPresenter`).
@MainActor
enum ShortFeedPresenter {
    private static let maxRetryCount = 6
    private static weak var currentHost: ShortFeedHostingController?

    /// Lối mở chuẩn (P4–P6): `launch` dựng bằng `ShortFeedLaunch.list` / `.explore` / `.single`.
    static func present(_ launch: ShortFeedLaunch, modelContainer: ModelContainer) {
        switch launch.mode {
        case .items:
            present(
                source: ShortFeedItemsSource(launch: launch),
                entries: launch.entries,
                startId: launch.startId,
                modelContainer: modelContainer
            )
        case .drama:
            AppLogger.shared.log("❌ [ShortFeed] Feed phim ngắn nhiều tập chưa có nguồn — chưa mở được")
        }
    }

    /// Lối mở cho nguồn feed tự dựng (phim ngắn nhiều tập — đợt sau).
    static func present(
        source: any ShortFeedSource,
        entries: [ShortFeedEntry],
        startId: String,
        modelContainer: ModelContainer,
        retryCount: Int = 0
    ) {
        guard !entries.isEmpty else {
            AppLogger.shared.log("❌ [ShortFeed] Không có video nào để mở feed")
            return
        }
        if let host = currentHost, host.presentingViewController != nil, !host.isBeingDismissed {
            AppLogger.shared.log("⚠️ [ShortFeed] Feed đang mở ⇒ bỏ qua lượt mở mới")
            return
        }
        guard let top = VideoPlayerPresenter.findTopViewController() else {
            AppLogger.shared.log("❌ [ShortFeed] Không tìm được màn để trình bày feed")
            return
        }
        if top.isBeingPresented || top.isBeingDismissed {
            guard retryCount < maxRetryCount else {
                AppLogger.shared.log("❌ [ShortFeed] Trình bày feed thất bại: màn trên cùng đang chuyển cảnh quá lâu")
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                MainActor.assumeIsolated {
                    present(source: source, entries: entries, startId: startId, modelContainer: modelContainer, retryCount: retryCount + 1)
                }
            }
            return
        }

        let model = ShortFeedModel(source: source, entries: entries, startId: startId)
        let host = ShortFeedHostingController(rootView: AnyView(EmptyView()))
        host.modalPresentationStyle = .overFullScreen
        host.onCoverBegan = { [weak model] in model?.coverBegan() }
        host.onCoverEnded = { [weak model] in model?.coverEnded() }
        host.onClosed = { [weak model] in model?.shutdown() }
        host.rootView = AnyView(
            ShortFeedScreen(model: model, onClose: { [weak host] in host?.closeFeed() })
                .appAccentTint()
                .modelContainer(modelContainer)
        )
        currentHost = host
        AppLogger.shared.log("🎞️ [ShortFeed] Mở feed từ danh sách (tiện ích=\(source.packageId), \(entries.count) video)")
        if VideoOrientationLock.isInterfaceLandscape {
            ShortFeedHostingController.requestPortrait()
        }
        top.present(host, animated: true) {
            VideoOrientationLock.refreshSupportedOrientations()
        }
    }
}
