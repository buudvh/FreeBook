import SwiftData
import SwiftUI

/// Item `type: "short"` của tiện ích loại video ⇒ **feed dọc toàn màn** (hợp đồng "Short video feed"), không phải màn xem
/// phim. Mọi lối mở item danh sách đã gọi `openIfVideo` nên item `short` tự vào đây (feed một video); màn có hàng chờ
/// (danh sách, Khám phá, Tìm) dựng `ShortFeedLaunch` đủ rồi gọi `openShortFeed`.
///
/// Item `short` của tiện ích truyện / tranh vẫn mở Chi tiết như cũ (plan 2026-12-16 "Không làm").
extension ContentDetailRouter {
    /// Item `short` (không phân biệt hoa thường) của tiện ích loại video.
    static func isShortFeedItem(itemType: String?, packageId: String) -> Bool {
        guard let itemType, ShortFeedItemMapper.isShort(itemType) else { return false }
        return directKind(itemType: itemType, packageId: packageId) == .video
    }

    /// Mở feed từ một launch đã dựng. Màn xem phim (của `VideoWatchPresenter`) đang mở bên dưới ⇒ mở màn xem như cũ thay
    /// cho feed: nút ⓘ của feed đóng màn xem cũ trước khi mở màn mới, feed nằm trên sẽ bị đóng theo.
    static func openShortFeed(_ launch: ShortFeedLaunch, modelContainer: ModelContainer) {
        if VideoWatchPresenter.hasOpenScreen,
           let entry = launch.entries.first(where: { $0.id == launch.startId }),
           let detailUrl = entry.detailUrl {
            AppLogger.shared.log("🎞️ [ShortFeed] Màn xem phim đang mở bên dưới ⇒ mở video ngắn ở màn xem thay cho feed")
            VideoWatchPresenter.present(
                VideoWatchRequest(
                    packageId: launch.packageId,
                    detailUrl: detailUrl,
                    sourceName: launch.sourceName,
                    host: ExtensionHostResolver.nonEmpty(entry.host),
                    title: ExtensionHostResolver.nonEmpty(entry.name),
                    coverUrl: ExtensionHostResolver.nonEmpty(entry.cover)
                ),
                modelContainer: modelContainer
            )
            return
        }
        ShortFeedPresenter.present(launch, modelContainer: modelContainer)
    }

    /// Item `short` không có ngữ cảnh danh sách ⇒ feed một video. `false` ⇒ không phải item `short` có link (chỗ gọi mở
    /// như cũ).
    static func openSingleShortFeed(_ item: ExtensionItemResult, packageId: String, sourceName: String, modelContainer: ModelContainer) -> Bool {
        guard let launch = ShortFeedLaunch.single(item, packageId: packageId, sourceName: sourceName) else { return false }
        openShortFeed(launch, modelContainer: modelContainer)
        return true
    }
}
