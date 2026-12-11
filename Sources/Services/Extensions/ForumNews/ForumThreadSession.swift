import Foundation
import Observation

/// Trạng thái màn đọc **chủ đề diễn đàn** (plan 2026-12-10 đợt D): tải trang qua `posts.js`, nhớ **chuỗi token** các trang +
/// `total_pages` (`ForumThreadPageStore` — token mờ kiểu Weibo), tách khối ngoài main, ghi Lịch sử / tiến độ.
///
/// **Cuộn vô hạn** (1.3.1273, anh Bửu: "Sửa lại phân trang đọc tin tức và diễn đàn thành load vô hạn"): các trang đã tải
/// luôn là một **dãy liền** `firstLoadedPage...lastLoadedPage`, bài của chúng nối thành một danh sách (`items`).
/// - Mở chủ đề / nhảy trang ở sheet danh sách trang (trang chưa tải) ⇒ dãy = đúng trang đó (`open`).
/// - Cuộn tới cuối ⇒ nối trang kế (`loadNext`); dừng khi hết token trang kế hoặc trang không thêm bài mới.
/// - Dãy không bắt đầu từ trang 1 ⇒ **tự tải** trang trước khi một trong `previousLead` bài đầu dãy hiện (1.3.1288), **mỗi
///   lần một trang** (1.3.1289, anh Bửu: "lướt lên nhưng load tận 4 5 chương"): tải xong thì chờ bài đầu màn hình cách đầu
///   dãy ≥ `previousLead` (người đọc cuộn qua trang vừa chèn) mới tự tải tiếp. Chèn lên trên ⇒ `prependToken` tăng, màn bù
///   offset (`ForumPrependScrollKeeper`) ⇒ chỗ đọc đứng yên. Hàng đầu dãy: vòng xoay / nút (lỗi ⇒ "Thử lại", không tự thử).
/// - Trang đang đọc (`pageIndex`) = trang của bài đầu màn hình ⇒ nhãn "Trang i/N" ở header, tiến độ (`currentChapterIndex`
///   = trang, `currentChapterPage` = chỉ số bài **trong trang** đó — nghĩa lưu không đổi so với bản từng trang).
///
/// Token trang i: đã biết ⇒ token đó; chưa biết mà có `total_pages` ⇒ `"<i+1>"` (hợp đồng: có tổng thì nhảy trang được bằng
/// số trang); không ⇒ không nhảy được (chỉ nối tiếp khi cuộn).
@MainActor
@Observable
final class ForumThreadSession {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String, link: SourceErrorLink?)
    }

    /// Trạng thái nạp thêm ở một đầu của dãy trang.
    enum EdgeState: Equatable {
        case idle
        case loading
        case failed(String)
    }

    /// Một bài đã tách khối (nội dung + chữ ký), kèm trang và vị trí trong trang (tiến độ).
    struct PostItem: Identifiable, Equatable, Sendable {
        let post: ForumPost
        let blocks: [RichBlock]
        let signature: [RichBlock]
        /// Duy nhất trong cả chủ đề: id của script / `floor:` giữ nguyên (bỏ trùng giữa các trang theo nó), id dự phòng
        /// theo vị trí (`#<i>`, lặp lại ở mọi trang) thêm số trang phía trước.
        let id: String
        let pageIndex: Int
        let indexInPage: Int
    }

    let request: ForumNewsReaderRequest
    let bookId: String
    private(set) var phase: Phase = .loading
    /// Trang đang đọc — trang của bài đầu màn hình (trang mở khi chưa có bài nào).
    private(set) var pageIndex = 0
    private(set) var pages = ForumThreadPageStore.Pages.firstPage
    private(set) var items: [PostItem] = []
    private(set) var firstLoadedPage = 0
    private(set) var lastLoadedPage = 0
    private(set) var nextState: EdgeState = .idle
    private(set) var previousState: EdgeState = .idle
    /// Link "Mở link lỗi" của lần nối trang lỗi gần nhất (dựng ngay trong `catch`, khuôn `extensions-js.md`); đóng trình
    /// duyệt ⇒ màn gọi `retry()` ⇒ nối lại.
    private(set) var edgeErrorLink: SourceErrorLink?
    /// Bài cần cuộn tới (mở lại từ Kệ, nhảy tới trang đã tải — không dùng khi chèn trang trước); cuộn xong ⇒ `consume…`.
    private(set) var scrollTarget: String?
    /// Tăng mỗi lần dựng lại dãy trang (mở / nhảy trang chưa tải) — loại kết quả tải của dãy cũ.
    private(set) var pageGeneration = 0

    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var edgeTasks: [Bool: Task<Void, Never>] = [:]
    @ObservationIgnored private var progressTask: Task<Void, Never>?
    /// Trang nối thêm mà không có bài mới (trang web quay về trang cũ) ⇒ thôi nối, kẻo tải mãi.
    @ObservationIgnored private var stalled = false
    @ObservationIgnored private var loadedIds: Set<String> = []
    /// Đã có `Book` cho chủ đề / bài báo này — màn đọc theo dõi để bật nút kệ ngay khi sách vừa được tạo (sách tạo **sau** khi
    /// trang hiện, `recordOpen`); chưa có ⇒ không ghi tiến độ.
    private(set) var bookExists: Bool
    @ObservationIgnored private var currentItemIndex = 0
    private(set) var prependToken = 0 // tăng mỗi lần chèn trang trước (cùng lượt với `items`) ⇒ màn bù offset
    @ObservationIgnored private var previousArmed = true // được tự tải trang trước — chặn tải dây chuyền
    private static let previousLead = 3

    init(request: ForumNewsReaderRequest, bookId: String, bookExists: Bool) {
        self.request = request
        self.bookId = bookId
        self.bookExists = bookExists
        if let saved = ForumThreadPageStore.shared.pages(bookId: bookId) { pages = saved }
    }

    // MARK: - Trang

    var totalPages: Int? { pages.totalPages }

    var pageTitle: String { ForumNewsLibraryRecorder.pageTitle(pageIndex: pageIndex, totalPages: pages.totalPages) }

    /// Còn trang sau dãy đã tải ⇒ cuộn tới cuối là nối tiếp.
    var canLoadNext: Bool { phase == .loaded && !stalled && token(for: lastLoadedPage + 1) != nil }

    /// Dãy không bắt đầu từ trang 1 ⇒ hàng "Tải trang trước" ở đầu.
    var canLoadPrevious: Bool { phase == .loaded && firstLoadedPage > 0 }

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

    /// Dựng lại dãy trang từ trang `index` (bỏ mọi trang đã tải).
    func open(pageIndex index: Int, restoringItem: Int? = nil) {
        guard let token = token(for: index) else { return }
        flushProgress()
        cancelLoads()
        pageIndex = index
        firstLoadedPage = index
        lastLoadedPage = index
        phase = .loading
        items = []
        loadedIds = []
        stalled = false
        nextState = .idle
        previousState = .idle
        edgeErrorLink = nil
        currentItemIndex = restoringItem ?? 0
        previousArmed = true
        pageGeneration += 1
        let generation = pageGeneration
        loadTask = Task { [weak self] in
            await self?.loadAnchor(index: index, token: token, restoringItem: restoringItem, generation: generation)
        }
    }

    /// Chạm một trang ở sheet danh sách trang: trang đã nằm trong dãy (có bài) ⇒ chỉ cuộn tới bài đầu của nó; không ⇒ dựng
    /// lại dãy từ trang đó.
    func jump(toPage index: Int) {
        if phase == .loaded, let first = items.first(where: { $0.pageIndex == index }) {
            scrollTarget = first.id
        } else {
            open(pageIndex: index)
        }
    }

    /// "Thử lại" (màn lỗi, đóng trình duyệt "Mở link lỗi"): trang mở lỗi ⇒ mở lại; nối trang lỗi ⇒ nối lại.
    func retry() {
        if phase != .loaded {
            open(pageIndex: firstLoadedPage)
        } else if case .failed = nextState {
            retryNext()
        } else if case .failed = previousState {
            loadPrevious()
        }
    }

    func consumeScrollTarget() { scrollTarget = nil }

    private func token(for index: Int) -> String? {
        guard index >= 0 else { return nil }
        if index < pages.tokens.count { return pages.tokens[index] }
        if index == pages.tokens.count, let next = pages.nextToken { return next }
        if let total = pages.totalPages, index < total { return String(index + 1) }
        return nil
    }

    private func cancelLoads() {
        loadTask?.cancel()
        loadTask = nil
        edgeTasks.values.forEach { $0.cancel() }
        edgeTasks.removeAll()
    }

    private func loadAnchor(index: Int, token: String, restoringItem: Int?, generation: Int) async {
        do {
            let parsed = try await fetch(index: index, token: token)
            guard !Task.isCancelled, generation == pageGeneration else { return }
            accept(parsed, at: .append)
            phase = .loaded
            if let restoringItem, restoringItem > 0, let target = items.first(where: { $0.indexInPage == restoringItem }) {
                scrollTarget = target.id
            }
            await recordOpen()
        } catch is CancellationError {
            return
        } catch {
            guard generation == pageGeneration else { return }
            let link = SourceErrorLink.resolve(from: error, fallback: request.detailUrl, host: request.host)
            phase = .failed(message: error.localizedDescription, link: link)
        }
    }

    // MARK: - Nối hai đầu

    /// Bài `id` vừa hiện: vài bài đầu ⇒ tải trước trang trước; vài bài cuối ⇒ nối trang kế trước khi chạm chân danh sách.
    func itemAppeared(_ id: String) {
        if items.prefix(Self.previousLead).contains(where: { $0.id == id }) { preloadPrevious() }
        guard nextState == .idle, canLoadNext, items.suffix(3).contains(where: { $0.id == id }) else { return }
        loadNext()
    }

    /// Nối trang sau trang cuối của dãy. Bỏ qua khi đang nối, nối lỗi (chờ "Thử lại") hoặc hết trang.
    func loadNext() {
        guard nextState == .idle else { return }
        loadEdge(append: true)
    }

    func retryNext() {
        guard case .failed = nextState else { return }
        nextState = .idle
        loadEdge(append: true)
    }

    /// Tự chèn trang trước; bỏ qua khi chưa được lại (`previousArmed`), đang tải / lỗi, hoặc còn cuộn tới bài cũ (`scrollTarget`).
    func preloadPrevious() {
        guard previousArmed, previousState == .idle, scrollTarget == nil, canLoadPrevious else { return }
        previousArmed = false
        loadEdge(append: false)
    }

    /// Chèn trang trước trang đầu của dãy (nút "Thử lại" / "Tải trang trước" của hàng đầu dãy).
    func loadPrevious() {
        guard previousState != .loading else { return }
        loadEdge(append: false)
    }

    private func loadEdge(append: Bool) {
        let index = append ? lastLoadedPage + 1 : firstLoadedPage - 1
        guard phase == .loaded, append ? canLoadNext : canLoadPrevious, let token = token(for: index) else { return }
        edgeErrorLink = nil
        setEdge(.loading, append: append)
        let generation = pageGeneration
        edgeTasks[append] = Task { [weak self] in
            guard let self else { return }
            do {
                let parsed = try await self.fetch(index: index, token: token)
                guard !Task.isCancelled, generation == self.pageGeneration else { return }
                // Chèn trang trước: không `scrollTarget` (cuộn bù trễ = giật) — màn bù offset theo `prependToken`.
                let added = self.accept(parsed, at: append ? .append : .prepend)
                if append, added == 0 { self.stalled = true }
                if !append, added > 0 { self.prependToken += 1 }
                self.setEdge(.idle, append: append)
            } catch is CancellationError {
                guard generation == self.pageGeneration else { return }
                self.setEdge(.idle, append: append)
            } catch {
                guard !Task.isCancelled, generation == self.pageGeneration else { return }
                AppLogger.shared.log("❌ [ForumThread] Không tải được trang \(index + 1): \(error.localizedDescription)")
                self.edgeErrorLink = SourceErrorLink.resolve(from: error, fallback: self.request.detailUrl,
                                                             host: self.request.host)
                self.setEdge(.failed(error.localizedDescription), append: append)
            }
            self.edgeTasks[append] = nil
        }
    }

    private func setEdge(_ state: EdgeState, append: Bool) {
        if append { nextState = state } else { previousState = state }
    }

    // MARK: - Tải + tách khối

    private struct ParsedPage {
        let page: ForumPostsPage
        let index: Int
        let token: String
        let items: [PostItem]
    }

    private enum Placement {
        case append
        case prepend
    }

    private func fetch(index: Int, token: String) async throws -> ParsedPage {
        guard let ext = ExtensionLibraryRepository.snapshot(packageId: request.packageId), !ext.localPath.isEmpty else {
            throw NSError(domain: "ForumThreadSession", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "Tiện ích nguồn chưa được cài hoặc đã bị gỡ."])
        }
        let page = try await ExtensionManager.shared.forumPosts(
            localPath: ext.localPath, downloadUrl: ext.downloadUrl, configJson: ext.configJson,
            url: request.detailUrl, page: token
        )
        try Task.checkCancellation()
        let parsed = await Task.detached(priority: .userInitiated) { Self.parse(page.posts, pageIndex: index) }.value
        return ParsedPage(page: page, index: index, token: token, items: parsed)
    }

    /// Ghi token + tổng trang, đưa bài mới (bỏ bài trùng id đã có) vào dãy. Trả số bài thêm được.
    @discardableResult
    private func accept(_ parsed: ParsedPage, at placement: Placement) -> Int {
        remember(page: parsed.page, index: parsed.index, token: parsed.token)
        let fresh = parsed.items.filter { !loadedIds.contains($0.id) }
        loadedIds.formUnion(fresh.map(\.id))
        switch placement {
        case .append:
            items += fresh
            lastLoadedPage = max(lastLoadedPage, parsed.index)
        case .prepend:
            items = fresh + items
            firstLoadedPage = min(firstLoadedPage, parsed.index)
        }
        return fresh.count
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

    nonisolated private static func parse(_ posts: [ForumPost], pageIndex: Int) -> [PostItem] {
        posts.enumerated().map { offset, post in
            PostItem(post: post, blocks: blocks(post.content, markdown: post.contentIsMarkdown, base: post.url),
                     signature: blocks(post.signature, markdown: post.signatureIsMarkdown, base: post.url),
                     id: post.id.hasPrefix("#") ? "p\(pageIndex)\(post.id)" : post.id,
                     pageIndex: pageIndex, indexInPage: offset)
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

    /// Bài đầu màn hình đổi ⇒ trang đang đọc + tiến độ sau 3 s; cách đầu dãy ≥ `previousLead` ⇒ lại được tự tải trang trước.
    func noteVisibleItem(_ id: String?) {
        guard let id, let index = items.firstIndex(where: { $0.id == id }) else { return }
        if index >= Self.previousLead { previousArmed = true }
        let item = items[index]
        guard item.pageIndex != pageIndex || item.indexInPage != currentItemIndex else { return }
        pageIndex = item.pageIndex
        currentItemIndex = item.indexInPage
        scheduleProgressSave(immediately: false)
    }

    /// Ghi ngay (vào nền, đóng màn, dựng lại dãy trang).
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
