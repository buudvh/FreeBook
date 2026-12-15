import Foundation

/// Nguồn chữ chương cho TTS của màn đọc diễn đàn / tin tức (1.3.1291, `TTSExternalChapterSource`, plan
/// `Docs/Plans/2026-12-11-plan-forum-news-tts.md`).
///
/// - **Diễn đàn**: mỗi trang một chương (`index` = trang, tên "Trang i/N"). Trang màn đã tải ⇒ dựng chữ từ bài của màn
///   (`seed`); trang chưa có (anh Bửu chọn "Tự sang trang sau") ⇒ tải bằng `posts.js` với token ở `ForumThreadPageStore`,
///   ghi token trang sau vào kho rồi nối thêm chương vào hàng đợi TTS (`updateChaptersQueue`). Id bài tách bằng đúng
///   `ForumThreadSession.parse` ⇒ khoá khối trùng màn (tô câu).
/// - **Tin tức**: một chương (tên bài), chữ dựng từ khối của bài.
/// - Tiến độ: dòng ⇒ chỉ số bài trong trang / khối (`progressIndex`).
/// - Giữ chữ tối đa `cacheLimit` trang gần trang vừa tải nhất.
@MainActor
final class ForumNewsTTSProvider: TTSExternalChapterProvider {
    enum Kind {
        case forum
        case news(title: String)
    }

    let kind: Kind
    let bookId: String
    let request: ForumNewsReaderRequest
    /// Chỉ đọc bài chủ thớt (màn đang bật "Chỉ xem chủ thớt" lúc bấm Nghe) — cả trang màn đã tải lẫn trang tự tải.
    let onlyOP: Bool
    private var scripts: [Int: ForumNewsTTSScript] = [:]

    private static let cacheLimit = 12
    static let newsChapterUrl = "forum-news-article"

    init(kind: Kind, bookId: String, request: ForumNewsReaderRequest, onlyOP: Bool = false) {
        self.kind = kind
        self.bookId = bookId
        self.request = request
        self.onlyOP = onlyOP
    }

    /// Chữ TTS của một trang diễn đàn (`items` theo thứ tự trong trang); `onlyOP` ⇒ chỉ bài chủ thớt. Không có câu nào để đọc
    /// ⇒ một dòng thông báo thay vì chương rỗng (TTS bỏ chương rỗng kèm toast lỗi): trang không có bài chủ thớt, hoặc bài chủ
    /// thớt chỉ có ảnh / video.
    static func forumScript(_ items: [ForumThreadSession.PostItem], page: Int, onlyOP: Bool) -> ForumNewsTTSScript {
        guard onlyOP else { return .forumPage(items) }
        let opItems = items.filter { $0.post.isOP }
        let script = ForumNewsTTSScript.forumPage(opItems)
        guard script.lines.isEmpty else { return script }
        guard let firstOP = opItems.first else {
            return .notice("Trang \(page + 1): không có bài chủ thớt.", itemIndex: items.last?.indexInPage ?? 0)
        }
        return .notice("Trang \(page + 1): bài chủ thớt không có chữ để đọc.", itemIndex: firstOP.indexInPage)
    }

    /// Bài của màn cho trang `page` (diễn đàn) / khối của bài báo (`page` = 0).
    func seed(page: Int, script: ForumNewsTTSScript) {
        scripts[page] = script
    }

    func script(for page: Int) -> ForumNewsTTSScript? {
        scripts[page]
    }

    /// Hàng đợi chương cho `startSpeaking` — có cả trang `including` (trang bắt đầu đọc).
    func chapters(including page: Int) -> [TTSChapterInfo] {
        switch kind {
        case .news(let title):
            return [TTSChapterInfo(title: title, url: Self.newsChapterUrl, index: 0)]
        case .forum:
            return Self.chapters(from: ForumThreadPageStore.shared.pages(bookId: bookId) ?? .firstPage, minimumCount: page + 1)
        }
    }

    func rawContent(for chapter: TTSChapterInfo) async throws -> String {
        if let script = scripts[chapter.index] { return script.content }
        guard case .forum = kind else { throw Self.error("Bài báo chưa tải xong.") }
        let index = chapter.index
        let pages = ForumThreadPageStore.shared.pages(bookId: bookId) ?? .firstPage
        guard let token = pages.token(for: index) else { throw Self.error("Không mở được trang \(index + 1).") }
        guard let ext = ExtensionLibraryRepository.snapshot(packageId: request.packageId), !ext.localPath.isEmpty else {
            throw Self.error("Tiện ích nguồn chưa được cài hoặc đã bị gỡ.")
        }
        let page = try await ExtensionManager.shared.forumPosts(
            localPath: ext.localPath, downloadUrl: ext.downloadUrl, configJson: ext.configJson,
            url: request.detailUrl, page: token
        )
        try Task.checkCancellation()
        let posts = page.posts
        let items = await Task.detached(priority: .userInitiated) { ForumThreadSession.parse(posts, pageIndex: index) }.value
        // Đọc lại kho (màn có thể vừa ghi thêm trang) rồi mới ghi token trang này + trang sau.
        let updated = (ForumThreadPageStore.shared.pages(bookId: bookId) ?? pages)
            .remembering(page: page, index: index, token: token)
        ForumThreadPageStore.shared.save(updated, bookId: bookId)
        let script = Self.forumScript(items, page: index, onlyOP: onlyOP)
        store(script, page: index)
        TTSManager.shared.updateChaptersQueue(Self.chapters(from: updated, minimumCount: index + 1), for: bookId)
        AppLogger.shared.log("🎧 [ForumTTS] Tải trang \(index + 1) cho TTS: \(items.count) bài, \(script.lines.count) dòng")
        return script.content
    }

    func progressIndex(chapterIndex: Int, lineId: Int) -> Int? {
        scripts[chapterIndex]?.itemIndex(forLine: lineId)
    }

    // MARK: - Nội bộ

    private func store(_ script: ForumNewsTTSScript, page: Int) {
        scripts[page] = script
        guard scripts.count > Self.cacheLimit else { return }
        let farthest = scripts.keys.sorted { abs($0 - page) > abs($1 - page) }
        for key in farthest.prefix(scripts.count - Self.cacheLimit) { scripts[key] = nil }
    }

    /// Mọi trang đã biết (+ trang sau trang cuối nếu còn) thành chương; `chapters.index` = trang.
    private static func chapters(from pages: ForumThreadPageStore.Pages, minimumCount: Int) -> [TTSChapterInfo] {
        let known = pages.totalPages ?? (pages.tokens.count + (pages.nextToken == nil ? 0 : 1))
        let count = max(known, minimumCount, 1)
        return (0..<count).map { index in
            TTSChapterInfo(
                title: ForumNewsLibraryRecorder.pageTitle(pageIndex: index, totalPages: pages.totalPages),
                url: "forum-page-\(index)",
                index: index
            )
        }
    }

    private static func error(_ message: String) -> NSError {
        NSError(domain: "ForumNewsTTSProvider", code: -1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
