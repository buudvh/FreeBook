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
    /// `items` dàn phẳng thành hàng (đầu bài / từng khối / cuối bài — `ForumThreadRow`), dựng lại **cùng lượt** mỗi khi
    /// `items` đổi (`rebuildRows`) ⇒ màn không tự tính trong `body`, `prependToken` đổi cùng lượt với hàng mới.
    private(set) var rows: [ForumThreadRow] = []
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
    @ObservationIgnored private(set) var currentItemIndex = 0
    private(set) var prependToken = 0 // tăng mỗi lần chèn trang trước (cùng lượt với `items`) ⇒ màn bù offset
    @ObservationIgnored private var previousArmed = true // được tự tải trang trước — chặn tải dây chuyền
    private static let previousLead = 3
    /// Chỉ xem chủ thớt (kế hoạch 2026-12-15 mục 21) — theo phiên màn, không lưu; `visibleItems` = bài đang hiện.
    private(set) var showsOnlyOP = false
    @ObservationIgnored private(set) var visibleItems: [PostItem] = []
    /// Chỉ xem chủ thớt mà `scanPauseLimit` trang nối liền không có bài chủ thớt ⇒ thôi tự nối (chống tải dây chuyền: chân
    /// danh sách còn trên màn ⇒ `LoadMoreFooter` bắn lại mỗi trang), chờ người đọc bấm "Tải thêm".
    private(set) var scanPaused = false
    @ObservationIgnored private var emptyScanPages = 0
    private static let scanPauseLimit = 3

    init(request: ForumNewsReaderRequest, bookId: String, bookExists: Bool) {
        self.request = request
        self.bookId = bookId
        self.bookExists = bookExists
        if let saved = ForumThreadPageStore.shared.pages(bookId: bookId) { pages = saved }
    }

    // MARK: - Trang

    /// Còn trang sau dãy đã tải ⇒ cuộn tới cuối là nối tiếp.
    var canLoadNext: Bool { phase == .loaded && !stalled && token(for: lastLoadedPage + 1) != nil }

    /// Dãy không bắt đầu từ trang 1 ⇒ hàng "Tải trang trước" ở đầu.
    var canLoadPrevious: Bool { phase == .loaded && firstLoadedPage > 0 }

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
        rebuildRows()
        loadedIds = []
        stalled = false
        resetScan()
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

    /// Cuộn theo bài TTS đang đọc (`ForumNewsTTSFollower`).
    func follow(itemId: String) { scrollTarget = itemId }

    private func token(for index: Int) -> String? { pages.token(for: index) }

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

    /// Bài `id` vừa hiện: vài bài đầu ⇒ tải trước trang trước; vài bài cuối ⇒ nối trang kế trước khi chạm chân danh sách
    /// (xét trên bài **đang hiện** — chỉ xem chủ thớt thì bài cuối dãy có thể đang ẩn).
    func itemAppeared(_ id: String) {
        if visibleItems.prefix(Self.previousLead).contains(where: { $0.id == id }) { preloadPrevious() }
        guard nextState == .idle, canLoadNext, visibleItems.suffix(3).contains(where: { $0.id == id }) else { return }
        loadNext()
    }

    /// Nối trang sau trang cuối của dãy. Bỏ qua khi đang nối, nối lỗi (chờ "Thử lại"), hết trang hoặc đang tạm dừng quét
    /// (`scanPaused`); `userInitiated` (nút "Tải thêm", TTS đọc sang trang chưa tải) ⇒ bỏ tạm dừng, đếm lại từ đầu.
    func loadNext(userInitiated: Bool = false) {
        if userInitiated { resetScan() }
        guard nextState == .idle, !scanPaused else { return }
        loadEdge(append: true)
    }

    /// Bật / tắt chỉ xem chủ thớt; giữ chỗ đọc ở bài hiện được đầu tiên từ bài đang đọc trở đi (không có ⇒ gần nhất phía trước).
    func setShowsOnlyOP(_ on: Bool) {
        guard on != showsOnlyOP else { return }
        let current = items.firstIndex { $0.pageIndex == pageIndex && $0.indexInPage == currentItemIndex } ?? 0
        showsOnlyOP = on
        resetScan()
        rebuildRows()
        let shown = Set(visibleItems.map(\.id))
        let target = items[current...].first { shown.contains($0.id) } ?? items[..<current].last { shown.contains($0.id) }
        if let target { follow(itemId: target.id) }
    }

    private func resetScan() {
        emptyScanPages = 0
        scanPaused = false
    }

    /// Chỉ xem chủ thớt: trang `index` vừa nối không có bài chủ thớt ⇒ đếm; đủ `scanPauseLimit` trang liền ⇒ tạm dừng.
    private func noteScanned(page index: Int) {
        guard showsOnlyOP else { return }
        guard !items.contains(where: { $0.pageIndex == index && $0.post.isOP }) else {
            emptyScanPages = 0
            return
        }
        emptyScanPages += 1
        if emptyScanPages >= Self.scanPauseLimit { scanPaused = true }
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
                let rowsBefore = self.rows.count
                let added = self.accept(parsed, at: append ? .append : .prepend)
                if append, added == 0 { self.stalled = true }
                if append { self.noteScanned(page: index) }
                // Chỉ khi thật sự có hàng mới hiện ra phía trên: trang trước toàn bài bị ẩn (chỉ xem chủ thớt) mà vẫn tăng
                // token thì `ForumPrependScrollKeeper` bật 0,8 s và cộng nhầm một lần đổi cao khác (ảnh dưới màn về) vào offset.
                if !append, added > 0, self.rows.count > rowsBefore { self.prependToken += 1 }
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
        rebuildRows()
        return fresh.count
    }

    private func rebuildRows() {
        visibleItems = showsOnlyOP ? items.filter { $0.post.isOP } : items
        rows = ForumThreadRow.rows(for: visibleItems)
    }

    /// Cập nhật chuỗi token + tổng trang sau một trang tải xong, lưu lại.
    private func remember(page: ForumPostsPage, index: Int, token: String) {
        // Gộp với kho trước (nguồn TTS `ForumNewsTTSProvider` có thể đã biết thêm trang phía sau — đừng ghi đè mất).
        pages = (ForumThreadPageStore.shared.pages(bookId: bookId) ?? pages).remembering(page: page, index: index, token: token)
        ForumThreadPageStore.shared.save(pages, bookId: bookId)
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
        guard let id, let index = visibleItems.firstIndex(where: { $0.id == id }) else { return }
        if index >= Self.previousLead { previousArmed = true }
        let item = visibleItems[index]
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
}
