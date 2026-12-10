import Foundation
import Observation

/// Trạng thái màn đọc **chủ đề diễn đàn** (plan `2026-12-10-plan-forum-news-extension.md` đợt D, mockup F3 / F4): tải
/// từng trang qua `posts.js` (`ExtensionManager.forumPosts`), nhớ **chuỗi token** các trang đã biết + `total_pages`
/// (`ForumThreadPageStore`, mở lại đúng trang dù token là chuỗi mờ kiểu Weibo), tách nội dung từng bài thành khối ngoài
/// main, ghi Lịch sử / tiến độ (`ForumNewsLibraryRecorder`).
///
/// Token trang i: đã biết ⇒ token đó; chưa biết mà có `total_pages` ⇒ `"<i+1>"` (hợp đồng: có tổng thì nhảy trang được bằng
/// số trang); không ⇒ không nhảy được (chỉ ‹ › tuần tự).
@MainActor
@Observable
final class ForumThreadSession {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String, link: SourceErrorLink?)
    }

    /// Một bài đã tách khối (nội dung + chữ ký).
    struct PostItem: Identifiable, Equatable, Sendable {
        let post: ForumPost
        let blocks: [RichBlock]
        let signature: [RichBlock]
        var id: String { post.id }
    }

    let request: ForumNewsReaderRequest
    let bookId: String
    private(set) var phase: Phase = .loading
    private(set) var pageIndex = 0
    private(set) var pages = ForumThreadPageStore.Pages.firstPage
    private(set) var items: [PostItem] = []
    /// Bài cần cuộn tới sau khi trang tải xong (mở lại từ Kệ); màn đọc xong thì `consumeScrollTarget()`.
    private(set) var scrollTarget: String?
    /// Tăng mỗi lần đổi trang ⇒ màn cuộn về đầu.
    private(set) var pageGeneration = 0

    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var progressTask: Task<Void, Never>?
    /// Đã có `Book` cho chủ đề / bài báo này — màn đọc theo dõi để bật nút kệ ngay khi sách vừa được tạo (sách tạo **sau** khi
    /// trang hiện, `recordOpen`); chưa có ⇒ không ghi tiến độ.
    private(set) var bookExists: Bool
    @ObservationIgnored private var currentItemIndex = 0

    init(request: ForumNewsReaderRequest, bookId: String, bookExists: Bool) {
        self.request = request
        self.bookId = bookId
        self.bookExists = bookExists
        if let saved = ForumThreadPageStore.shared.pages(bookId: bookId) { pages = saved }
    }

    // MARK: - Trang

    var totalPages: Int? { pages.totalPages }

    var pageTitle: String { ForumNewsLibraryRecorder.pageTitle(pageIndex: pageIndex, totalPages: pages.totalPages) }

    var hasPrevious: Bool { pageIndex > 0 }

    var hasNext: Bool {
        if let total = pages.totalPages { return pageIndex + 1 < total }
        return pageIndex + 1 < pages.tokens.count || pages.nextToken != nil
    }

    /// Số trang hiện được trong sheet danh sách trang: có tổng ⇒ tổng; không ⇒ các trang đã biết.
    var listedPageCount: Int { pages.totalPages ?? pages.tokens.count }

    func canOpen(pageIndex index: Int) -> Bool {
        token(for: index) != nil
    }

    func start() {
        let startPage = max(request.startPageIndex ?? 0, 0)
        scrollTarget = nil
        if canOpen(pageIndex: startPage) {
            open(pageIndex: startPage, restoringItem: request.startPostIndex)
        } else {
            // Token trang đã lưu mất (sách cũ / dữ liệu bị dọn) ⇒ về trang 1, không cuộn tới bài cũ.
            open(pageIndex: 0)
        }
    }

    func open(pageIndex index: Int, restoringItem: Int? = nil) {
        guard let token = token(for: index) else { return }
        flushProgress()
        loadTask?.cancel()
        pageIndex = index
        phase = .loading
        items = []
        currentItemIndex = restoringItem ?? 0
        pageGeneration += 1
        loadTask = Task { [weak self] in
            await self?.load(index: index, token: token, restoringItem: restoringItem)
        }
    }

    func retry() {
        open(pageIndex: pageIndex)
    }

    func next() { if hasNext { open(pageIndex: pageIndex + 1) } }

    func previous() { if hasPrevious { open(pageIndex: pageIndex - 1) } }

    func consumeScrollTarget() { scrollTarget = nil }

    private func token(for index: Int) -> String? {
        guard index >= 0 else { return nil }
        if index < pages.tokens.count { return pages.tokens[index] }
        if index == pages.tokens.count, let next = pages.nextToken { return next }
        if let total = pages.totalPages, index < total { return String(index + 1) }
        return nil
    }

    private func load(index: Int, token: String, restoringItem: Int?) async {
        guard let ext = ExtensionLibraryRepository.snapshot(packageId: request.packageId), !ext.localPath.isEmpty else {
            phase = .failed(message: "Tiện ích nguồn chưa được cài hoặc đã bị gỡ.", link: nil)
            return
        }
        do {
            let page = try await ExtensionManager.shared.forumPosts(
                localPath: ext.localPath, downloadUrl: ext.downloadUrl, configJson: ext.configJson,
                url: request.detailUrl, page: token
            )
            try Task.checkCancellation()
            let parsed = await Task.detached(priority: .userInitiated) { Self.parse(page.posts) }.value
            guard !Task.isCancelled, pageIndex == index else { return }
            remember(page: page, index: index, token: token)
            items = parsed
            phase = .loaded
            if let restoringItem, restoringItem > 0, restoringItem < parsed.count {
                scrollTarget = parsed[restoringItem].id
            }
            await recordOpen()
        } catch is CancellationError {
            return
        } catch {
            guard pageIndex == index else { return }
            let link = SourceErrorLink.resolve(from: error, fallback: request.detailUrl, host: request.host)
            phase = .failed(message: error.localizedDescription, link: link)
        }
    }

    /// Cập nhật chuỗi token + tổng trang sau một trang tải xong, lưu lại.
    private func remember(page: ForumPostsPage, index: Int, token: String) {
        var updated = pages
        if index < updated.tokens.count {
            updated.tokens[index] = token
        } else {
            // Nhảy bằng số trang (có tổng) có thể bỏ cách trang ⇒ lấp chỗ trống bằng số trang.
            while updated.tokens.count < index { updated.tokens.append(String(updated.tokens.count + 1)) }
            updated.tokens.append(token)
        }
        if let total = page.totalPages { updated.totalPages = total }
        if index == updated.tokens.count - 1 {
            updated.nextToken = page.next
        } else if let next = page.next, index + 1 < updated.tokens.count, updated.tokens[index + 1] != next {
            // Token trang sau đổi (con trỏ mới) ⇒ các trang biết sau đó không còn tin được.
            updated.tokens = Array(updated.tokens.prefix(index + 1))
            updated.nextToken = next
        }
        pages = updated
        ForumThreadPageStore.shared.save(updated, bookId: bookId)
    }

    nonisolated private static func parse(_ posts: [ForumPost]) -> [PostItem] {
        posts.map { post in
            PostItem(post: post, blocks: blocks(post.content, markdown: post.contentIsMarkdown, base: post.url),
                     signature: blocks(post.signature, markdown: post.signatureIsMarkdown, base: post.url))
        }
    }

    nonisolated private static func blocks(_ text: String, markdown: Bool, base: String) -> [RichBlock] {
        guard !text.isEmpty else { return [] }
        let baseURL = base.isEmpty ? nil : base
        return markdown ? RichMarkdownParser.parse(text, baseURL: baseURL) : RichContentParser.parse(html: text, baseURL: baseURL)
    }

    // MARK: - Thư viện / tiến độ

    private func recordOpen() async {
        if !bookExists {
            bookExists = await ForumNewsLibraryRecorder.ensureBook(libraryItem, bookExists: false, pageTitle: pageTitle)
        } else {
            ForumNewsBookKindStore.shared.record(.forum, bookId: bookId, packageId: request.packageId)
        }
        ForumNewsReadMarks.shared.markRead(packageId: request.packageId, link: request.detailUrl)
        scheduleProgressSave(immediately: true)
    }

    /// Bài đầu màn hình đổi (cuộn) ⇒ ghi tiến độ sau 3 giây (như Reader).
    func noteVisibleItem(_ id: String?) {
        guard let id, let index = items.firstIndex(where: { $0.id == id }), index != currentItemIndex else { return }
        currentItemIndex = index
        scheduleProgressSave(immediately: false)
    }

    /// Ghi ngay (vào nền, đóng màn, đổi trang).
    func flushProgress() {
        guard phase == .loaded else { return }
        scheduleProgressSave(immediately: true)
    }

    private func scheduleProgressSave(immediately: Bool) {
        progressTask?.cancel()
        // Chưa có `Book` (thiếu tên / tạo lỗi) ⇒ không có chỗ ghi tiến độ.
        guard bookExists else { return }
        let bookId = bookId, page = pageIndex, item = currentItemIndex, title = pageTitle
        progressTask = Task {
            if !immediately {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard !Task.isCancelled else { return }
            }
            await ForumNewsLibraryRecorder.checkpoint(bookId: bookId, pageIndex: page, itemIndex: item, title: title)
        }
    }

    var libraryItem: ForumNewsLibraryRecorder.Item {
        ForumNewsLibraryRecorder.Item(
            bookId: bookId, kind: .forum, packageId: request.packageId, detailUrl: request.detailUrl,
            title: request.title ?? "", author: request.author ?? "", coverUrl: request.coverUrl ?? "",
            sourceName: request.sourceName, host: request.host
        )
    }
}
