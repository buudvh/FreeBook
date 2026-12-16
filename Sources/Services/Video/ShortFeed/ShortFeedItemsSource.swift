import Foundation
import SwiftData

/// Nguồn của feed item `type: "short"` (danh sách, khám phá, tìm một nguồn — hợp đồng "Short video feed"):
/// - lặp video, **không ghi gì** vào thư viện khi vuốt (không tiến độ, không Lịch sử);
/// - tải thêm qua `ShortFeedPager` (các nguồn nối của `ShortFeedLaunch`);
/// - luôn phát track **đầu** (không server đã nhớ);
/// - lưu = chạy `detail` + đủ mục lục rồi đưa lên Kệ (`VideoWatchShelfAdder`, cùng định danh với màn xem phim).
@MainActor
final class ShortFeedItemsSource: ShortFeedSource {
    let packageId: String
    let sourceName: String
    let endAction: ShortFeedModel.EndAction = .loop

    private let pager: ShortFeedPager

    init(launch: ShortFeedLaunch) {
        packageId = launch.packageId
        sourceName = launch.sourceName
        pager = ShortFeedPager(
            packageId: launch.packageId,
            continuations: launch.continuations,
            configJson: launch.configJson,
            knownIds: Set(launch.entries.map(\.id))
        )
    }

    var canLoadMore: Bool { !pager.isExhausted }

    func loadMore() async -> [ShortFeedEntry] {
        await pager.nextBatch()
    }

    func resolveRequest(for entry: ShortFeedEntry, onScreen: Bool) -> ShortFeedResolver.Request {
        let detailUrl = entry.detailUrl
        // Id xác định như màn xem phim khi chưa có `Book` — chỉ cho ngữ cảnh nguồn (Legado), feed không tạo `Book`.
        let bookId = detailUrl.map { BookIdUtils.make(extensionPackageId: packageId, detailUrl: $0) }
        return ShortFeedResolver.Request(
            entry: entry,
            bookId: bookId,
            bookUrl: detailUrl,
            preferredServerTitle: nil,
            onScreen: onScreen
        )
    }

    func startSeconds(for entry: ShortFeedEntry) -> Double? { nil }

    func noteProgress(_ entry: ShortFeedEntry, seconds: Double, duration: Double, isFinal: Bool) {}

    func isSaved(_ entry: ShortFeedEntry, in context: ModelContext) -> Bool {
        guard let detailUrl = entry.detailUrl else { return false }
        return VideoWatchRequest.findBook(packageId: packageId, detailUrl: detailUrl, in: context)?.isOnShelf == true
    }

    func save(_ entry: ShortFeedEntry, modelContainer: ModelContainer) async -> VideoWatchShelfAdder.Outcome {
        await VideoWatchShelfAdder.add(watchRequest(for: entry), modelContainer: modelContainer)
    }

    func watchRequest(for entry: ShortFeedEntry) -> VideoWatchRequest {
        VideoWatchRequest(
            packageId: packageId,
            detailUrl: entry.detailUrl ?? "",
            sourceName: sourceName,
            host: ExtensionHostResolver.nonEmpty(entry.host),
            title: ExtensionHostResolver.nonEmpty(entry.name),
            coverUrl: ExtensionHostResolver.nonEmpty(entry.cover)
        )
    }

    func headerTitle(for entry: ShortFeedEntry, index: Int, total: Int) -> String? { nil }
}
