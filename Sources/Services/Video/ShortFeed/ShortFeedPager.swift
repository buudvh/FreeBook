import Foundation

/// Tải thêm cho feed item (`ShortFeedItemsSource`): đi **lần lượt** các nguồn nối trang (`ShortFeedPageSource`), mỗi lần
/// `nextBatch()` trả ít nhất một trang feed mới, hoặc `[]` khi mọi nguồn đã cạn.
///
/// Không dùng chung `PaginatedNovelLoader` (luật dừng `>= 10` mục / trang không hợp feed — trang của tiện ích short hay
/// ít mục). Luật dừng **một nguồn**: trang không có token kế (danh sách có `{0}` trong `input` thì vẫn đi số trang kế),
/// token lặp lại, hoặc `maxBarrenPages` trang liền không thêm item `short` mới nào (trang lỗi cũng tính, sau
/// `retryDelay`) ⇒ sang nguồn sau. Item không phải `short` bị bỏ; bỏ trùng theo `ShortFeedEntry.id` với mọi mục đã có.
///
/// Gọi script ở chế độ **nền** (không `SourceRuntime.userInitiated`): người dùng đang xem video, không phải đang chờ trang.
@MainActor
final class ShortFeedPager {
    private struct Page {
        let entries: [ShortFeedEntry]
        let next: ShortFeedPageSource?
    }

    private let packageId: String
    /// Cấu hình bộ lọc của màn danh sách; `nil` ⇒ cấu hình đã lưu của tiện ích (đọc lúc gọi).
    private let configJsonOverride: String?
    private var queue: [ShortFeedPageSource]
    private var knownKeys: Set<String>
    private var barrenPages = 0
    private(set) var isExhausted: Bool

    private static let maxBarrenPages = 3
    private static let retryDelay: UInt64 = 1_500_000_000

    init(packageId: String, continuations: [ShortFeedPageSource], configJson: String?, knownIds: Set<String>) {
        self.packageId = packageId
        self.configJsonOverride = configJson
        self.queue = continuations
        self.knownKeys = knownIds
        self.isExhausted = continuations.isEmpty
    }

    /// Mục đã có trong hàng chờ từ chỗ khác (vd feed tự thêm) — để không lặp lại.
    func noteKnown(_ ids: [String]) {
        knownKeys.formUnion(ids)
    }

    func nextBatch() async -> [ShortFeedEntry] {
        while let source = queue.first {
            guard !Task.isCancelled else { return [] }
            guard let ext = ExtensionLibraryRepository.snapshot(packageId: packageId), !ext.localPath.isEmpty else {
                AppLogger.shared.log("❌ [ShortFeed] Tải thêm: tiện ích \(packageId) chưa cài hoặc đã gỡ ⇒ dừng nối trang")
                queue = []
                break
            }
            do {
                let page = try await fetch(source, ext: ext)
                guard !Task.isCancelled else { return [] }
                let fresh = ShortFeedItemMapper.unique(page.entries, excluding: knownKeys)
                knownKeys.formUnion(fresh.map(\.id))
                advance(to: page.next)
                if fresh.isEmpty {
                    noteBarren(reason: "\(source.logLabel) không có video short mới")
                    continue
                }
                barrenPages = 0
                AppLogger.shared.log("🎞️ [ShortFeed] Tải thêm \(source.logLabel): +\(fresh.count) video")
                return fresh
            } catch {
                if error is CancellationError || Task.isCancelled { return [] }
                AppLogger.shared.log("❌ [ShortFeed] Tải thêm \(source.logLabel) lỗi: \(error.localizedDescription)")
                noteBarren(reason: "lỗi")
                if !queue.isEmpty, queue.first == source {
                    try? await Task.sleep(nanoseconds: Self.retryDelay)
                }
            }
        }
        isExhausted = true
        return []
    }

    // MARK: - Hàng nguồn

    /// Thay nguồn đầu bằng trang kế của nó; hết trang ⇒ bỏ nguồn, đếm lại từ đầu cho nguồn sau.
    private func advance(to next: ShortFeedPageSource?) {
        guard !queue.isEmpty else { return }
        if let next {
            queue[0] = next
        } else {
            queue.removeFirst()
            barrenPages = 0
        }
    }

    /// Một trang không thêm gì (hoặc lỗi): đủ `maxBarrenPages` lần liền ⇒ bỏ nguồn đang đi.
    private func noteBarren(reason: String) {
        barrenPages += 1
        guard barrenPages >= Self.maxBarrenPages, !queue.isEmpty else { return }
        let dropped = queue.removeFirst()
        barrenPages = 0
        AppLogger.shared.log("⚠️ [ShortFeed] \(Self.maxBarrenPages) trang liền không có video mới (\(reason)) ⇒ thôi nối \(dropped.logLabel)")
    }

    // MARK: - Gọi script

    private func fetch(_ source: ShortFeedPageSource, ext: Extension) async throws -> Page {
        let configJson = configJsonOverride ?? ext.configJson
        switch source {
        case .listScript(let script, let input, let page, let token):
            let (results, rawNext) = try await SourceRuntime.shared.executeCustomScript(
                localPath: ext.localPath,
                downloadUrl: ext.downloadUrl,
                scriptFileName: script,
                input: input,
                page: page,
                pageUrl: token,
                configJson: configJson
            )
            let entries = ShortFeedItemMapper.entries(from: results, packageId: packageId)
            let next: ShortFeedPageSource?
            if let token = Self.nextToken(rawNext, previous: token) {
                next = .listScript(script: script, input: input, page: page + 1, token: token)
            } else if rawNext == nil, !results.isEmpty, PaginatedNovelLoader.hasPagePlaceholder(input) {
                next = .listScript(script: script, input: input, page: page + 1, token: nil)
            } else {
                next = nil
            }
            return Page(entries: entries, next: next)

        case .search(let query, let page, let token):
            let (results, rawNext) = try await SourceRuntime.shared.searchPage(
                localPath: ext.localPath,
                downloadUrl: ext.downloadUrl,
                query: query,
                page: page,
                pageToken: token,
                configJson: configJson
            )
            let entries = ShortFeedItemMapper.entries(from: results, packageId: packageId)
            // Trang 1 gửi số trang làm token ⇒ nguồn trả lại đúng số đó là lặp.
            let next = Self.nextToken(rawNext, previous: token ?? String(page)).map {
                ShortFeedPageSource.search(query: query, page: page + 1, token: $0)
            }
            return Page(entries: entries, next: next)

        case .exploreSection(let section, let token):
            let result = try await ExtensionManager.shared.exploreSectionPage(
                localPath: ext.localPath,
                downloadUrl: ext.downloadUrl,
                configJson: configJson,
                section: section,
                page: token
            )
            let entries = ShortFeedItemMapper.entries(from: result.items, packageId: packageId)
            let next = Self.nextToken(result.next, previous: token).map { ShortFeedPageSource.exploreSection(section, token: $0) }
            return Page(entries: entries, next: next)
        }
    }

    /// Token trang kế dùng được: khác rỗng và khác token vừa gửi (nguồn trả lại token cũ ⇒ quay vòng).
    private static func nextToken(_ raw: String?, previous: String?) -> String? {
        guard let token = ExtensionHostResolver.nonEmpty(raw), token != previous else { return nil }
        return token
    }
}
