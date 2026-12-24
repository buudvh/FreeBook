import Foundation

/// Số liệu của popup "Chi tiết sách" (`BookInfoSheet`, 1.3.1422): tổng số chương, chương đã tải, chương đang đọc. Đọc mục lục
/// ở `ChapterStore` + bản tải theo loại; dòng nhóm `section` không tính là chương. Bất biến — đổi gì thì nạp lại.
struct BookInfoStats: Sendable, Equatable {
    /// Số chương / tập / bài của mục lục trên máy; `0` = chưa có mục lục.
    let totalCount: Int
    /// Số chương / tập đã tải trọn vẹn.
    let downloadedCount: Int
    /// Chỉ số chương / tập xoá được (phim: gồm bản tải dở, trừ tập đang tải).
    let deletableIndices: [Int]
    /// Chương đang đọc trong mục lục; `nil` = không còn trong mục lục.
    let current: Current?

    struct Current: Sendable, Equatable {
        /// Thứ tự từ 1, không tính dòng nhóm.
        let ordinal: Int
        /// Tên đã qua pipeline (dịch / phồn → giản); có thể rỗng.
        let title: String
        /// Link `http(s)` đã ghép host; rỗng = không có link mở được.
        let link: String
    }

    static func load(
        bookId: String, packageId: String, kind: ExtensionContentKind, host: String?, chapterIndex: Int
    ) async -> BookInfoStats {
        let toc = ((try? await ChapterStore.shared.fetchOrderedTOC(bookId: bookId)) ?? []).filter { !$0.isSection }
        var completed = 0
        var deletable: [Int] = []
        switch kind {
        case .text, .unsupported:
            deletable = toc.filter { $0.isCached && $0.length > 0 }.map(\.index)
            completed = deletable.count
        case .comic:
            deletable = await Task.detached(priority: .userInitiated) {
                ComicOfflineStore.downloadedChapterIndexes(bookId: bookId).sorted()
            }.value
            completed = deletable.count
        case .video:
            let listing = await DownloadedEpisodeCoordinator.listing(bookId: bookId, packageId: packageId)
            deletable = listing.items.filter(\.isDeletable).map(\.index)
            completed = listing.completedCount
        case .audio, .forum, .news:
            break
        }
        var current: Current?
        if let position = toc.firstIndex(where: { $0.index == chapterIndex }) {
            let chapter = toc[position]
            let options = ChineseTextPipeline.options(bookId: bookId, packageId: packageId)
            current = Current(
                ordinal: position + 1,
                title: ChineseTextPipeline.chapterTitle(chapter.title, storedTranslation: chapter.titleTrans, options)
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                link: webLink(chapter.url, host: chapter.host, fallbackHost: host, packageId: packageId)
            )
        }
        return BookInfoStats(
            totalCount: toc.count, downloadedCount: completed, deletableIndices: deletable, current: current
        )
    }

    /// Link `http(s)` mở được của truyện / chương: ghép `host` (host chương → host truyện → `source` của tiện ích) khi là
    /// đường dẫn tương đối; không ra link web (`local://`, mã riêng của tiện ích) ⇒ rỗng.
    static func webLink(_ raw: String, host: String?, fallbackHost: String? = nil, packageId: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.lowercased().hasPrefix("local") else { return "" }
        let ownHost = ExtensionHostResolver.nonEmpty(host) ?? ExtensionHostResolver.nonEmpty(fallbackHost)
        let base = CoverRequestResolver.baseHost(itemHost: ownHost, packageId: packageId)
        let link = JSExecutor.cleanAndResolveUrl(trimmed, host: base)
        let lower = link.lowercased()
        return lower.hasPrefix("http://") || lower.hasPrefix("https://") ? link : ""
    }

    /// Xoá bản tải (`indices` = `deletableIndices`) qua coordinator của từng loại; trả số chương / tập đã xoá. Mục lục và
    /// tiến độ đọc giữ nguyên.
    static func removeDownloads(bookId: String, kind: ExtensionContentKind, indices: [Int]) async throws -> Int {
        if kind == .video {
            return try await DownloadedEpisodeCoordinator.remove(bookId: bookId, indices: indices).count
        }
        return try await DownloadedChapterCoordinator.remove(
            bookId: bookId, indices: indices, isComic: kind == .comic
        ).removedIndices.count
    }
}
