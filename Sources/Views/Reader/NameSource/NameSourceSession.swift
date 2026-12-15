import Foundation
import Observation

/// Trạng thái màn "Name từ tiện ích" (plan `2026-12-10-plan-name-extension.md`, mockup N2–N5): chọn tiện ích loại `name`,
/// tìm truyện (`search.js`) hoặc dán link, chạy `name.js`, dựng + lọc + tra từ điển từng bộ, nhớ lần gần nhất
/// (`NameSourceResultStore`), duyệt từng bộ và lưu vào Name / VP riêng của truyện.
///
/// Ba bước trong một màn (`stage` + `reviewingPackId`): `.search` (N2) ⇒ `.packs` (N3) ⇒ màn duyệt một bộ thay cả gốc
/// (N4, như Lọc name local). Mọi việc nặng (lọc, tra từ điển, ghi file) chạy ngoài main; ghi file nối đuôi nhau
/// (`persistTask`) để bản cũ không đè bản mới.
@MainActor
@Observable
final class NameSourceSession {
    enum Stage: Equatable {
        case search
        case packs
    }

    enum LoadState: Equatable {
        case idle
        case loading
        case failed(String)
    }

    static let lastPackageKey = "nameSourceLastPackageId"

    let bookId: String
    /// Tên gốc của truyện (`Book.title`) — điền sẵn ô tìm.
    let bookTitle: String
    /// Link chi tiết của truyện — điền sẵn ô link khi khớp `regexp` của tiện ích.
    let bookDetailUrl: String

    var stage: Stage = .search
    var extensions: [Extension] = []
    var selectedPackageId: String?
    var query: String
    var link: String = ""
    var searchResults: [ExtensionItemResult] = []
    var searchNextPage: String?
    var searchState: LoadState = .idle
    var searchErrorLink: SourceErrorLink?
    var hasSearched = false
    var fetchState: LoadState = .idle
    var fetchErrorLink: SourceErrorLink?
    /// Link của lượt lấy name gần nhất — "Mở link lỗi" đóng lại thì thử lại đúng link này.
    var lastFetchURL: String?
    /// Lần lấy đang mở (vừa lấy, hoặc lần trước nạp từ kho).
    var run: NameSourceRun?
    /// Lần lấy đã lưu của truyện (dòng "Lần trước") — nạp lúc mở màn.
    var savedRunDate: Date?
    var reviewingPackId: String?
    /// Tăng mỗi lần áp lại luật ⇒ màn duyệt đọc lại danh sách (`NameSourceReviewContext`).
    var rulesRevision = 0

    @ObservationIgnored private var searchTask: Task<Void, Never>?
    @ObservationIgnored private var fetchTask: Task<Void, Never>?
    @ObservationIgnored private var persistTask: Task<Void, Never>?

    init(bookId: String, bookTitle: String, bookDetailUrl: String) {
        self.bookId = bookId
        self.bookTitle = bookTitle
        self.bookDetailUrl = bookDetailUrl
        self.query = bookTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Tiện ích

    var selectedExtension: Extension? {
        extensions.first { $0.packageId == selectedPackageId }
    }

    var selectedHasSearch: Bool {
        guard let ext = selectedExtension else { return false }
        return ExtensionManager.shared.hasScript(localPath: ext.localPath, scriptKey: "search")
    }

    /// Nạp danh sách tiện ích name + lần lấy đã lưu. Gọi khi màn hiện.
    func prepare(installed: [Extension]) {
        extensions = installed
            .filter { ExtensionFilterGroups.typeGroup(for: $0.type) == ExtensionFilterGroups.nameGroup }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let remembered = UserDefaults.standard.string(forKey: Self.lastPackageKey)
        if selectedPackageId == nil || selectedExtension == nil {
            selectedPackageId = extensions.first { $0.packageId == remembered }?.packageId ?? extensions.first?.packageId
        }
        prefillLink()
        if run == nil {
            let bid = bookId
            Task {
                let stored = await Task.detached(priority: .userInitiated) { NameSourceResultStore.load(bookId: bid) }.value
                guard self.run == nil else { return }
                self.run = stored
                self.savedRunDate = stored?.fetchedAt
            }
        }
    }

    func select(packageId: String) {
        guard packageId != selectedPackageId else { return }
        selectedPackageId = packageId
        UserDefaults.standard.set(packageId, forKey: Self.lastPackageKey)
        searchTask?.cancel()
        searchResults = []
        searchNextPage = nil
        searchState = .idle
        searchErrorLink = nil
        hasSearched = false
        prefillLink()
    }

    /// Link chi tiết của truyện khớp **cả chuỗi** `regexp` của tiện ích đang chọn ⇒ điền sẵn ô link.
    private func prefillLink() {
        guard let ext = selectedExtension, !bookDetailUrl.isEmpty else { return }
        let matches = ExtensionUrlMatcher.WholeMatcher(extensions: [ext]).matches(for: bookDetailUrl)
        if !matches.isEmpty {
            link = bookDetailUrl
        } else if link == bookDetailUrl {
            link = ""
        }
    }

    // MARK: - Tìm truyện

    func search() {
        guard let ext = selectedExtension, selectedHasSearch else { return }
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return }
        searchTask?.cancel()
        searchResults = []
        searchNextPage = nil
        searchErrorLink = nil
        searchState = .loading
        hasSearched = true
        searchTask = Task { await self.loadSearchPage(ext: ext, keyword: keyword, token: "1", appending: false) }
    }

    func loadMoreSearch() {
        guard let ext = selectedExtension, searchState == .idle, let token = searchNextPage else { return }
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        searchState = .loading
        searchTask = Task { await self.loadSearchPage(ext: ext, keyword: keyword, token: token, appending: true) }
    }

    private func loadSearchPage(ext: Extension, keyword: String, token: String, appending: Bool) async {
        do {
            let page = try await ExtensionManager.shared.searchPage(
                localPath: ext.localPath, downloadUrl: ext.downloadUrl, query: keyword, pageToken: token,
                configJson: ext.configJson
            )
            guard !Task.isCancelled else { return }
            let known = Set(searchResults.map(\.link))
            let fresh = page.results.filter { !known.contains($0.link) }
            searchResults = appending ? searchResults + fresh : page.results
            // Trang sau không thêm gì ⇒ coi như hết (tránh lặp vô hạn khi script trả lại cùng token).
            searchNextPage = (appending && fresh.isEmpty) || page.nextPage == token ? nil : page.nextPage
            searchState = .idle
        } catch {
            guard !(error is CancellationError), !Task.isCancelled else { return }
            searchState = .failed(error.localizedDescription)
            searchErrorLink = SourceErrorLink.resolve(from: error, fallback: ext.sourceUrl)
        }
    }

    // MARK: - Lấy name

    /// Chạy `name.js` với `url` (link dán / kết quả tìm), dựng mọi bộ ngoài main rồi chuyển sang danh sách bộ.
    func fetchNames(url rawURL: String) {
        guard let ext = selectedExtension else { return }
        let url = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !url.isEmpty else { return }
        fetchTask?.cancel()
        fetchErrorLink = nil
        fetchState = .loading
        lastFetchURL = url
        let bid = bookId
        let rules = NameSourceFilterSettingsStore.enabledRules()
        let blocked = LocalNameFilterBookBlocklistStore.effectiveTerms(bookId: bid)
        AppLogger.shared.log("🧩 [NameSource] Lấy name bằng \(ext.name)")
        let tappedAt = CFAbsoluteTimeGetCurrent()
        fetchTask = Task {
            do {
                let batch = try await ExtensionManager.shared.namePacks(
                    localPath: ext.localPath, downloadUrl: ext.downloadUrl, url: url, configJson: ext.configJson,
                    requestedAt: tappedAt
                )
                let packageId = ext.packageId
                let extensionName = ext.name
                let buildStartedAt = CFAbsoluteTimeGetCurrent()
                let built = await Task.detached(priority: .userInitiated) {
                    Self.buildRun(batch: batch, packageId: packageId, extensionName: extensionName, link: url,
                                  rules: rules, blocked: blocked, bookId: bid)
                }.value
                guard !Task.isCancelled else { return }
                let buildAndHopMs = Self.elapsedMs(since: buildStartedAt)
                run = built
                savedRunDate = built.fetchedAt
                fetchState = .idle
                stage = .packs
                persist()
                let lines = built.reviews.values.reduce(0) { $0 + $1.totalLines }
                AppLogger.shared.log("🧩 [NameSource] Lấy được \(built.packs.count) bộ, \(lines) dòng")
                AppLogger.shared.log(String(
                    format: "⏱️ [NameSource] Dựng bộ + về main %.0f ms · tổng từ lúc bấm tới danh sách bộ %.0f ms",
                    buildAndHopMs, Self.elapsedMs(since: tappedAt)
                ))
            } catch {
                guard !(error is CancellationError), !Task.isCancelled else { return }
                fetchState = .failed(error.localizedDescription)
                fetchErrorLink = SourceErrorLink.resolve(from: error, fallback: url)
            }
        }
    }

    /// ↻ ở danh sách bộ: lấy lại đúng link + tiện ích của lần đang mở (đè lần cũ).
    func refetch() {
        guard let run else { return }
        if extensions.contains(where: { $0.packageId == run.packageId }) {
            selectedPackageId = run.packageId
        }
        fetchNames(url: run.link)
    }

    /// Trình duyệt "Mở link lỗi" đóng lại (cookie đã chép) ⇒ thử lại việc vừa lỗi: lấy name trước, không thì tìm.
    func retryFailed() {
        if case .failed = fetchState, let lastFetchURL {
            fetchNames(url: lastFetchURL)
        } else if case .failed = searchState {
            search()
        }
    }

    /// Dòng "Lần trước": mở danh sách bộ của lần đã lưu.
    func openSavedRun() {
        guard run != nil else { return }
        stage = .packs
    }

    nonisolated static func buildRun(
        batch: NameSourcePack.Batch,
        packageId: String,
        extensionName: String,
        link: String,
        rules: Set<NameSourceFilterRule>,
        blocked: Set<String>,
        bookId: String
    ) -> NameSourceRun {
        // Một bộ tra từ điển cho mọi gói: Name / VP riêng của truyện đọc một lần (trước đây mỗi gói đọc lại cả hai file).
        let startedAt = CFAbsoluteTimeGetCurrent()
        let lookup = AIBookDataInspector.shared.nameLookupContext(bookId: bookId)
        let lookupMs = Self.elapsedMs(since: startedAt)
        var filterMs = 0.0
        var decorateMs = 0.0
        var reviews: [String: NameSourceRun.PackReview] = [:]
        for pack in batch.packs where !pack.hasError {
            let filterStartedAt = CFAbsoluteTimeGetCurrent()
            let built = NameSourceLineFilter.build(content: pack.content, rules: rules, blocked: blocked)
            let decorateStartedAt = CFAbsoluteTimeGetCurrent()
            filterMs += (decorateStartedAt - filterStartedAt) * 1000
            let decorated = AIBookDataInspector.shared.decorateExtractedNames(names: built.names, using: lookup)
            decorateMs += Self.elapsedMs(since: decorateStartedAt)
            reviews[pack.id] = NameSourceRun.PackReview(names: decorated, droppedCount: built.droppedCount, savedCount: nil)
        }
        AppLogger.shared.log(String(
            format: "⏱️ [NameSource] Dựng %d bộ %.0f ms: đọc từ điển riêng %.0f · tách + lọc dòng %.0f · tra từ điển %.0f",
            reviews.count, Self.elapsedMs(since: startedAt), lookupMs, filterMs, decorateMs
        ))
        return NameSourceRun(
            packageId: packageId, extensionName: extensionName, link: link, bookTitle: batch.title,
            fetchedAt: Date(), packs: batch.packs, reviews: reviews
        )
    }

    // MARK: - Duyệt

    var reviewingPack: NameSourcePack? {
        guard let reviewingPackId else { return nil }
        return run?.packs.first { $0.id == reviewingPackId }
    }

    func openPack(_ pack: NameSourcePack) {
        guard !pack.hasError, run?.reviews[pack.id] != nil else { return }
        reviewingPackId = pack.id
    }

    func reviewNames(packId: String) -> [AIExtractedName] {
        run?.reviews[packId]?.names ?? []
    }

    func updateReviewNames(_ names: [AIExtractedName]) {
        guard let packId = reviewingPackId, run?.reviews[packId] != nil else { return }
        run?.reviews[packId]?.names = names
    }

    /// ‹ ở màn duyệt / đóng màn / vào nền: ghi lại chỉnh tay.
    func leaveReview() {
        reviewingPackId = nil
        persist()
    }

    /// Áp lại luật đang bật lên mọi bộ (sheet "Luật lọc" đóng), giữ chỉnh tay.
    func reapplyRules() {
        guard var current = run else { return }
        let rules = NameSourceFilterSettingsStore.enabledRules()
        let blocked = LocalNameFilterBookBlocklistStore.effectiveTerms(bookId: bookId)
        for (packId, review) in current.reviews {
            current.reviews[packId]?.names = NameSourceLineFilter.reapply(review.names, rules: rules, blocked: blocked)
        }
        run = current
        rulesRevision += 1
        persist()
    }

    /// Đã lưu xong `saved` name từ bộ đang duyệt ⇒ cộng dồn số đã lưu, ghi lại, về danh sách bộ.
    ///
    /// Chép `PackReview` ra biến riêng rồi gán lại — **đừng** viết `run?.reviews[id]?.savedCount = (run?.reviews[id]?…) + n`:
    /// gán qua chuỗi `?.` mở quyền ghi `run` **trước** khi tính vế phải, vế phải lại đọc `run` ⇒ Swift chặn đọc / ghi chồng
    /// (`swift_beginAccess` → `fatalError`) — app văng mỗi lần lưu gói name thành công (1.3.1284, file crash 2026-12-11).
    func markSaved(_ saved: Int, packId: String) {
        guard var review = run?.reviews[packId] else { return }
        review.savedCount = (review.savedCount ?? 0) + saved
        run?.reviews[packId] = review
        if reviewingPackId == packId { reviewingPackId = nil }
        persist()
    }

    /// Ghi lần lấy đang mở xuống kho (nối đuôi lượt ghi trước).
    func persist() {
        guard let snapshot = run else { return }
        let bid = bookId
        let previous = persistTask
        persistTask = Task.detached(priority: .utility) {
            await previous?.value
            NameSourceResultStore.save(snapshot, bookId: bid)
        }
    }

    func cancel() {
        searchTask?.cancel()
        fetchTask?.cancel()
    }

    /// Mili giây từ mốc `CFAbsoluteTimeGetCurrent()` — cho các dòng `⏱️ [NameSource]`.
    nonisolated private static func elapsedMs(since start: CFAbsoluteTime) -> Double {
        (CFAbsoluteTimeGetCurrent() - start) * 1000
    }
}
