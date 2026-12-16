import SwiftData
import SwiftUI

/// Item `type: "short"` của tiện ích loại video ⇒ **feed dọc toàn màn** (hợp đồng "Short video feed"), không phải màn xem
/// phim. Mọi lối mở item danh sách đã gọi `openIfVideo` nên item `short` tự vào đây (feed một video); màn có hàng chờ
/// (danh sách, Khám phá, Tìm) dựng `ShortFeedLaunch` đủ rồi gọi `openShortFeed`.
///
/// Item `short` của tiện ích truyện / tranh vẫn mở Chi tiết như cũ (plan 2026-12-16 "Không làm").
///
/// Phim ngắn nhiều tập (`format: "short"` ở `detail`, dấu theo sách `ShortDramaBookStore`): phim đã có dấu ⇒ mở thẳng
/// feed dọc của phim (`openShortDramaIfMarked`); chưa có dấu ⇒ màn xem phim, `detail` về thì tự chuyển sang feed
/// (`VideoWatchHandoffHost`).
extension ContentDetailRouter {
    /// Item `short` (không phân biệt hoa thường) của tiện ích loại video.
    static func isShortFeedItem(itemType: String?, packageId: String) -> Bool {
        guard let itemType, ShortFeedItemMapper.isShort(itemType) else { return false }
        return directKind(itemType: itemType, packageId: packageId) == .video
    }

    /// Mở feed từ một launch đã dựng.
    /// - Mục được chạm là phim đã có dấu phim ngắn nhiều tập ⇒ feed tập của phim đó (`openShortDramaIfMarked`), không phải
    ///   feed item — màn có hàng chờ (danh sách, Khám phá, Tìm) gọi thẳng hàm này, không qua `openIfVideo`.
    /// - Màn xem phim (của `VideoWatchPresenter`) đang mở bên dưới ⇒ mở màn xem như cũ thay cho feed: nút ⓘ của feed đóng
    ///   màn xem cũ trước khi mở màn mới, feed nằm trên sẽ bị đóng theo.
    static func openShortFeed(_ launch: ShortFeedLaunch, modelContainer: ModelContainer) {
        if let entry = launch.entries.first(where: { $0.id == launch.startId }), let detailUrl = entry.detailUrl {
            let request = VideoWatchRequest(
                packageId: launch.packageId,
                detailUrl: detailUrl,
                sourceName: launch.sourceName,
                host: ExtensionHostResolver.nonEmpty(entry.host),
                title: ExtensionHostResolver.nonEmpty(entry.name),
                coverUrl: ExtensionHostResolver.nonEmpty(entry.cover)
            )
            if openShortDramaIfMarked(request, modelContainer: modelContainer) { return }
            if VideoWatchPresenter.hasOpenScreen {
                AppLogger.shared.log("🎞️ [ShortFeed] Màn xem phim đang mở bên dưới ⇒ mở video ngắn ở màn xem thay cho feed")
                VideoWatchPresenter.present(request, modelContainer: modelContainer)
                return
            }
        }
        ShortFeedPresenter.present(launch, modelContainer: modelContainer)
    }

    /// Phim đã có dấu phim ngắn nhiều tập ⇒ mở feed dọc mỗi tập một trang, đúng tập + giây đã xem, rồi trả `true`. Dấu thắng
    /// item `type: "short"`: `openIfVideo` và `openShortFeed` (màn có hàng chờ) đều xét dấu trước. Máy chưa có danh sách tập / không trình bày được feed ⇒ màn xem phim (tải mục lục rồi tự chuyển sang feed).
    /// Màn xem phim hoặc feed đang mở ⇒ `false`: đi lối màn xem như cũ (màn xem tự xét chuyển).
    static func openShortDramaIfMarked(_ request: VideoWatchRequest, modelContainer: ModelContainer) -> Bool {
        let context = modelContainer.mainContext
        let bookId = request.resolveBookId(in: context)
        guard ShortDramaBookStore.shared.isShortDrama(bookId: bookId) else { return false }
        // Chạm đúp: lượt trước còn đang dựng feed ⇒ nuốt lượt này (không mở màn xem chồng lên feed).
        if isOpeningShortDrama { return true }
        guard !VideoWatchPresenter.hasOpenScreen, !ShortFeedPresenter.hasOpenFeed else { return false }
        let book = ShortDramaFeedSource.fetchBook(bookId, in: context)
        let launch = BookContentLaunch(
            bookId: bookId,
            extensionPackageId: request.packageId,
            // Không khớp tập nào ⇒ `prepare` lấy tập đang xem của `Book` / tập đầu.
            chapterIndex: book?.currentChapterIndex ?? -1,
            onlineChapters: [],
            bookTitle: request.title,
            bookAuthor: nil,
            bookCoverUrl: request.coverUrl,
            bookDesc: nil,
            bookDetailUrl: request.detailUrl,
            bookSourceName: request.sourceName,
            initialParagraphIndex: nil,
            host: request.host
        )
        AppLogger.shared.log("🎬 [ShortDrama] Mở phim ngắn nhiều tập từ danh sách ⇒ feed dọc (bookId=\(bookId))")
        isOpeningShortDrama = true
        Task { @MainActor in
            defer { isOpeningShortDrama = false }
            let openWatch = { VideoWatchPresenter.present(request, modelContainer: modelContainer) }
            guard let prepared = await ShortDramaFeedSource.prepare(launch: launch, modelContainer: modelContainer) else {
                openWatch()
                return
            }
            ShortFeedPresenter.present(
                source: prepared.source,
                entries: prepared.entries,
                startId: prepared.startId,
                modelContainer: modelContainer,
                onGiveUp: openWatch
            )
            // Như `BookContentDestination`: lượt "Mở lại mục gần nhất" lúc khởi động thấy phim này.
            ReaderSessionRestoreStore.recordOpened(bookId: bookId)
        }
        return true
    }

    /// Có lượt `openShortDramaIfMarked` đang dựng feed (đọc mục lục trên máy).
    private static var isOpeningShortDrama = false

    /// Item `short` không có ngữ cảnh danh sách ⇒ feed một video. `false` ⇒ không phải item `short` có link (chỗ gọi mở
    /// như cũ).
    static func openSingleShortFeed(_ item: ExtensionItemResult, packageId: String, sourceName: String, modelContainer: ModelContainer) -> Bool {
        guard let launch = ShortFeedLaunch.single(item, packageId: packageId, sourceName: sourceName) else { return false }
        openShortFeed(launch, modelContainer: modelContainer)
        return true
    }
}
