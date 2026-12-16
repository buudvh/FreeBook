import Foundation

/// Dữ liệu mở feed video ngắn dọc (`ShortFeedPresenter.present(_:modelContainer:)`): tiện ích, hàng chờ ban đầu, mục bắt
/// đầu, các nguồn nối trang và chế độ.
///
/// Màn danh sách / khám phá / tìm kiếm dựng bằng các hàm `list` / `explore` / `single` bên dưới — mục được chạm phải là
/// item `short` có link, không thì hàm trả `nil` (chỗ gọi mở như cũ). Feed **không ghi gì** vào thư viện khi vuốt.
struct ShortFeedLaunch: Sendable {
    enum Mode: Hashable, Sendable {
        /// Feed item `type: "short"` (`ShortFeedItemsSource`): lặp video, không ghi tiến độ.
        case items
        /// Phim ngắn nhiều tập của một sách (`detail` trả `format: "short"`) — đợt P6 thêm nguồn riêng; presenter hiện chưa
        /// mở chế độ này (log ❌).
        case drama(bookId: String)
    }

    let packageId: String
    let sourceName: String
    /// Hàng chờ ban đầu, đã bỏ trùng theo `ShortFeedEntry.id`.
    let entries: [ShortFeedEntry]
    /// `id` của mục mở đầu tiên (luôn có trong `entries`).
    let startId: String
    /// Nguồn nối trang, gọi lần lượt khi còn ≤ 3 video (`ShortFeedPager`). Rỗng ⇒ feed dừng ở mục cuối.
    let continuations: [ShortFeedPageSource]
    /// Cấu hình tiện ích màn danh sách đang dùng (bộ lọc vừa áp); `nil` ⇒ `configJson` đã lưu của tiện ích.
    let configJson: String?
    let mode: Mode

    init(
        packageId: String,
        sourceName: String,
        entries: [ShortFeedEntry],
        startId: String,
        continuations: [ShortFeedPageSource] = [],
        configJson: String? = nil,
        mode: Mode = .items
    ) {
        self.packageId = packageId
        self.sourceName = sourceName
        self.entries = entries
        self.startId = startId
        self.continuations = continuations
        self.configJson = configJson
        self.mode = mode
    }

    // MARK: - Dựng từ màn danh sách

    /// Danh sách / tìm một nguồn: mọi item `short` đang hiện (đúng thứ tự) + nguồn nối trang kế (`continuation`, thường
    /// `.listScript(…, page: trang đã tải + 1, token: data2)` hoặc `.search(…)`). `nil` khi `tapped` không phải item
    /// `short` có link.
    static func list(
        items: [ExtensionItemResult],
        tapped: ExtensionItemResult,
        packageId: String,
        sourceName: String,
        continuation: ShortFeedPageSource?,
        configJson: String? = nil
    ) -> ShortFeedLaunch? {
        let sourceHost = ShortFeedItemMapper.sourceHost(packageId: packageId)
        guard let start = ShortFeedItemMapper.entry(from: tapped, sourceHost: sourceHost) else { return nil }
        return make(
            entries: ShortFeedItemMapper.entries(from: items, packageId: packageId),
            start: start,
            packageId: packageId,
            sourceName: sourceName,
            continuations: continuation.map { [$0] } ?? [],
            configJson: configJson
        )
    }

    /// Một section Khám phá: item `short` của section + nguồn nối (`exploreContinuations`). `nil` khi `tapped` không phải
    /// item `short` mở chi tiết được.
    static func explore(
        items: [ExploreItem],
        tapped: ExploreItem,
        packageId: String,
        sourceName: String,
        continuations: [ShortFeedPageSource],
        configJson: String? = nil
    ) -> ShortFeedLaunch? {
        let sourceHost = ShortFeedItemMapper.sourceHost(packageId: packageId)
        guard let start = ShortFeedItemMapper.entry(from: tapped, sourceHost: sourceHost) else { return nil }
        return make(
            entries: ShortFeedItemMapper.entries(from: items, packageId: packageId),
            start: start,
            packageId: packageId,
            sourceName: sourceName,
            continuations: continuations,
            configJson: configJson
        )
    }

    /// Một item lẻ (không có ngữ cảnh danh sách — router mở từ chỗ không đưa hàng chờ). `nil` khi không phải item `short`.
    static func single(_ item: ExtensionItemResult, packageId: String, sourceName: String) -> ShortFeedLaunch? {
        list(items: [item], tapped: item, packageId: packageId, sourceName: sourceName, continuation: nil)
    }

    /// Nguồn nối của một section Khám phá theo hợp đồng: section tự nạp còn `data2` (`sectionToken`, chỉ section **cuối**
    /// xếp dọc mới cuộn tiếp) ⇒ nối section trước; rồi `more` kiểu `list` có `script` ⇒ đi tiếp danh sách đó từ trang 1.
    static func exploreContinuations(section: ExploreSection, sectionToken: String?) -> [ShortFeedPageSource] {
        var result: [ShortFeedPageSource] = []
        if !section.script.isEmpty, let token = ExtensionHostResolver.nonEmpty(sectionToken) {
            result.append(.exploreSection(section, token: token))
        }
        if let more = section.more, more.kind == .list, let script = ExtensionHostResolver.nonEmpty(more.script) {
            result.append(.listScript(script: script, input: more.input, page: 1, token: nil))
        }
        return result
    }

    private static func make(
        entries: [ShortFeedEntry],
        start: ShortFeedEntry,
        packageId: String,
        sourceName: String,
        continuations: [ShortFeedPageSource],
        configJson: String?
    ) -> ShortFeedLaunch {
        // Mục được chạm luôn có trong hàng chờ (màn gọi có thể đưa danh sách đã lọc khác đi).
        let queue = entries.contains(where: { $0.id == start.id }) ? entries : [start] + entries
        return ShortFeedLaunch(
            packageId: packageId,
            sourceName: sourceName,
            entries: ShortFeedItemMapper.unique(queue),
            startId: start.id,
            continuations: continuations,
            configJson: configJson
        )
    }
}
