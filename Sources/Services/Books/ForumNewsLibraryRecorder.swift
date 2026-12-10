import Foundation

/// Ghi chủ đề / bài báo đã mở vào thư viện (plan `2026-12-10-plan-forum-news-extension.md`, anh Bửu chọn "Vào Kệ /
/// Lịch sử như truyện"; hợp đồng vbook: "lưu item vào lịch sử khi mở"). Cùng đường màn xem phim
/// (`VideoPlaybackSession.ensureHistoryBook`): chưa có `Book` ⇒ `saveChapterList` tạo sách `isOnShelf=false` kèm **một**
/// mục lục giả (link của item) — `isHistory` theo `ExtensionHistoryPolicy`; tiến độ đi `ReadingProgressStore.checkpoint`.
///
/// Nghĩa thứ tư của tiến độ: `currentChapterIndex` = chỉ số **trang** (0-based; bài báo luôn 0), `currentChapterPage` =
/// chỉ số **bài** trong trang (bài báo: chỉ số khối), `currentChapterTitle` = "Trang i/N" / "Trang i" (bài báo: "Bài báo")
/// — nhãn Kệ đọc thẳng tên này (`BookListRowSize.progressLabel`).
enum ForumNewsLibraryRecorder {
    struct Item: Sendable {
        let bookId: String
        let kind: ExtensionContentKind
        let packageId: String
        let detailUrl: String
        let title: String
        let author: String
        let coverUrl: String
        let sourceName: String
        let host: String?
    }

    /// Tạo sách lịch sử khi chưa có (`bookExists == false`), rồi ghi loại theo sách (item `type: forum|news` ở tiện ích
    /// loại khác). Lỗi ⇒ log, không ném (đọc vẫn được, chỉ không vào Lịch sử). Trả `true` khi sau lượt này **có** `Book`
    /// (đã có sẵn hoặc vừa tạo) — phiên chỉ ghi tiến độ khi có sách (thiếu tên / tạo lỗi ⇒ `false`, lần mở sau thử lại).
    @discardableResult
    static func ensureBook(_ item: Item, bookExists: Bool, pageTitle: String) async -> Bool {
        ForumNewsBookKindStore.shared.record(item.kind, bookId: item.bookId, packageId: item.packageId)
        guard !bookExists else { return true }
        let title = bookTitle(item.title)
        guard !title.isEmpty else {
            AppLogger.shared.log("⚠️ [ForumNews] Thiếu tên chủ đề / bài báo ⇒ không vào Lịch sử")
            return false
        }
        let recordsHistory = ExtensionHistoryPolicy.recordsHistory(packageId: item.packageId)
        let snapshot = TOCBookCreateSnapshot(
            bookId: item.bookId,
            title: title,
            author: item.author,
            coverUrl: item.coverUrl,
            desc: "",
            detailUrl: item.detailUrl,
            sourceName: item.sourceName,
            sourceUrl: item.detailUrl,
            extensionPackageId: item.packageId,
            currentChapterIndex: 0,
            currentChapterPage: 0,
            currentChapterTitle: pageTitle,
            isOnShelf: false,
            isHistory: recordsHistory,
            host: item.host
        )
        let chapter = ChapterMetadataSnapshot(title: pageTitle, url: item.detailUrl, index: 0, host: item.host)
        do {
            _ = try await ChapterContentRepository.shared.saveChapterList(
                bookId: item.bookId,
                createSnapshot: snapshot,
                chapters: [chapter],
                mode: .replaceFullTOC
            )
            let note = recordsHistory ? "" : " (tiện ích không lưu lịch sử)"
            AppLogger.shared.log("📰 [ForumNews] Đã tạo sách cho \(item.kind == .forum ? "chủ đề" : "bài báo")\(note)")
            return true
        } catch {
            AppLogger.shared.log("❌ [ForumNews] Không tạo được sách lịch sử: \(error.localizedDescription)")
            return false
        }
    }

    /// Ghi tiến độ (trang, bài trong trang, nhãn trang).
    static func checkpoint(bookId: String, pageIndex: Int, itemIndex: Int, title: String) async {
        guard !bookId.isEmpty else { return }
        let snapshot = ReadingProgressSnapshot(bookId: bookId, chapterIndex: pageIndex, paragraphIndex: itemIndex,
                                               chapterTitle: title)
        do {
            try await ReadingProgressStore.shared.checkpoint(snapshot)
        } catch {
            AppLogger.shared.log("❌ [ForumNews] Lỗi lưu tiến độ: \(error.localizedDescription)")
        }
    }

    /// Tên sách = tên chủ đề **bỏ nhãn** `<tag …>` (1.3.1280 — session làm tiện ích XamVN: Kệ / Lịch sử hiện nguyên chuỗi
    /// `<tag bg=…>Thảo luận</tag> Tên`; tên chủ đề của danh sách giữ nhãn để `ThreadTitleTagParser` vẽ chip). Tên chỉ có nhãn
    /// ⇒ ghép chữ các nhãn. Sách đã tạo trước bản này giữ tên cũ.
    static func bookTitle(_ raw: String) -> String {
        let plain = ThreadTitleTagParser.plainTitle(raw)
        guard plain.isEmpty else { return plain }
        return ThreadTitleTagParser.segments(raw).map(\.text).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Nhãn trang: "Trang i/N" khi có tổng, không thì "Trang i" (i đếm từ 1).
    static func pageTitle(pageIndex: Int, totalPages: Int?) -> String {
        if let totalPages, totalPages > 0 { return "Trang \(pageIndex + 1)/\(totalPages)" }
        return "Trang \(pageIndex + 1)"
    }
}
