import Foundation

/// Một nguồn chữ chương **ngoài** kho chương — xem `TTSExternalChapterSource`.
@MainActor
protocol TTSExternalChapterProvider: AnyObject {
    /// Chữ chương `chapter` (mỗi dòng một mục, không dòng rỗng, không xuống dòng trong dòng) — tải nếu chưa có.
    func rawContent(for chapter: TTSChapterInfo) async throws -> String
    /// Chỉ số ghi vào `Book.currentChapterPage` cho dòng `lineId` của chương; `nil` ⇒ giữ ID dòng như truyện chữ.
    func progressIndex(chapterIndex: Int, lineId: Int) -> Int?
}

/// Nguồn chữ chương **ngoài** kho chương cho TTS (1.3.1291, plan `Docs/Plans/2026-12-11-plan-forum-news-tts.md` — anh Bửu:
/// "thêm chức năng nghe cho tin tức và diễn đàn đi"). Chủ đề diễn đàn (mỗi trang một chương, tải bằng `posts.js`) và bài
/// báo (một chương) không có script `chap()` ⇒ `ChapterContentRepository` không tải được. Màn đọc đăng ký nguồn theo
/// `bookId` **trước** `startSpeaking`; mọi chỗ TTS tải chữ chương (chuyển chương, nạp trước chương kế, nhảy chương ở Mục
/// lục, đọc lại khi dịch lại / đổi bộ dịch) gọi `load(_:)` — có nguồn thì hỏi nguồn, không thì kho chương như cũ.
///
/// - Giữ **một** nguồn: đăng ký truyện mới ⇒ bỏ nguồn cũ (TTS mỗi lúc một truyện). Nguồn sống tiếp khi màn đọc đã đóng
///   (TTS còn đọc trang sau).
/// - Chữ nguồn đưa vào `normalizeProcessedContent` (không qua lọc rác lần này — `TTSBackgroundProcessor` lọc như mọi chương).
/// - Tiến độ: `TTSManager.progressSnapshot` hỏi `progressIndex` (sách diễn đàn lưu chỉ số bài trong trang, tin tức chỉ số
///   khối — không phải ID dòng).
@MainActor
enum TTSExternalChapterSource {
    private static var registered: (bookId: String, provider: TTSExternalChapterProvider)?

    static func register(_ provider: TTSExternalChapterProvider, bookId: String) {
        registered = (bookId, provider)
    }

    static func provider(for bookId: String) -> TTSExternalChapterProvider? {
        guard let registered, registered.bookId == bookId, !bookId.isEmpty else { return nil }
        return registered.provider
    }

    /// Tải chữ chương cho TTS: nguồn ngoài nếu truyện có, không thì `ChapterContentRepository`.
    nonisolated static func load(_ request: ChapterContentRequest) async throws -> ChapterContentResult {
        guard let provider = await provider(for: request.bookId) else {
            return try await ChapterContentRepository.shared.load(request)
        }
        let chapter = TTSChapterInfo(title: request.title, url: request.url, index: request.chapterIndex, host: request.host)
        let raw = try await provider.rawContent(for: chapter)
        guard !raw.isEmpty else { throw ChapterContentRepositoryError.emptyContent }
        let document = ChapterDocument(
            chapterIndex: request.chapterIndex,
            title: request.title,
            url: request.url,
            host: request.host,
            text: ChapterTextNormalizer.normalizeProcessedContent(raw)
        )
        return ChapterContentResult(document: document, origin: .extensionFetch)
    }

    /// Chỉ số tiến độ của nguồn ngoài cho dòng `lineId` (xem `TTSExternalChapterProvider.progressIndex`); truyện có nguồn
    /// mà dòng chưa rõ (chưa đọc dòng nào, -1) ⇒ 0 — đừng ghi ID dòng làm chỉ số bài. `nil` = truyện không có nguồn ngoài.
    static func progressIndex(bookId: String, chapterIndex: Int, lineId: Int) -> Int? {
        guard let provider = provider(for: bookId) else { return nil }
        return provider.progressIndex(chapterIndex: chapterIndex, lineId: lineId) ?? 0
    }
}
