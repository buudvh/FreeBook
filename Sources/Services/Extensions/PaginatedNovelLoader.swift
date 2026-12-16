import Foundation
import Combine

/// Nguồn dữ liệu dùng chung cho danh sách truyện có phân trang cuộn (load more),
/// sử dụng bởi `CategoryNovelsListView` (genres) và `DiscoveryCategoryTabView` (discovery).
/// Gói gọn việc gọi `executeCustomScript`, lọc/dedupe, state và auto-retry load-more.
@MainActor
final class PaginatedNovelLoader: ObservableObject {
    @Published private(set) var novels: [ExtensionItemResult] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isLoadingMore = false
    @Published private(set) var errorMessage = ""
    /// Link "Mở link lỗi" của `errorMessage` (lỗi trang 1) — gán/xoá cùng chỗ với chữ lỗi; `nil` ⇒ màn ẩn nút.
    @Published private(set) var errorLink: SourceErrorLink?
    @Published private(set) var canLoadMore = false
    /// Trang kế lỗi hết lượt tự thử ⇒ chân danh sách hiện "Thử lại" (`retryLoadMore()`); tự nạp khi cuộn tới bị chặn
    /// tới khi người dùng bấm, kéo làm mới hoặc áp bộ lọc.
    @Published private(set) var loadMoreError: String?
    /// "Mở link lỗi" của `loadMoreError` (1.3.1277 — Weibo báo phải đăng nhập ở trang 2 mà chân danh sách chỉ có "Thử lại");
    /// gán / xoá cùng chỗ với chữ lỗi.
    @Published private(set) var loadMoreErrorLink: SourceErrorLink?

    private let localPath: String
    private let downloadUrl: String
    private let scriptFileName: String
    private let input: String
    /// Đổi qua `reset(configJson:)` khi người dùng áp dụng bộ lọc của tiện ích. Đọc được từ ngoài để feed video ngắn nối
    /// trang bằng đúng cấu hình danh sách đang dùng (`DiscoveryNovelsLayoutView`).
    private(set) var configJson: String

    private var currentPage = 1
    private var nextPageUrl: String?
    /// Token (`pageUrl`) đã gửi cho trang vừa tải — trang 1 là `nil`; `shortFeedCursor` nhận ra nguồn trả lại token cũ.
    private var loadedPageToken: String?
    /// Trang vừa tải có mục (trước lọc trùng) — danh sách chỉ phân trang bằng `{0}` thì feed đi tiếp khi trang còn mục.
    private var loadedPageHadResults = false
    private var retryCount = 0
    /// Tăng mỗi lần `reset(configJson:)`: lượt tải của danh sách cũ về muộn thì bỏ, không chèn vào danh sách mới.
    private var generation = 0
    /// Tiện ích diễn đàn / tin tức (đọc `plugin.json` một lần, lúc trang đầu về): trang ít hơn 10 mục vẫn tải tiếp, dừng
    /// khi hết token trang kế **hoặc** trang không thêm mục mới (trang web chuyển về trang 1 ⇒ không quay vòng mãi).
    private lazy var pagesByTokenOnly: Bool = ExtensionContentKind.resolve(localPath: localPath).isForumNews

    init(
        localPath: String,
        downloadUrl: String = "",
        scriptFileName: String,
        input: String,
        configJson: String = "{}"
    ) {
        self.localPath = localPath
        self.downloadUrl = downloadUrl
        self.scriptFileName = scriptFileName
        self.input = input
        self.configJson = configJson
    }

    /// URL mục có chỗ cắm số trang: `{0}` của tiện ích JS, hoặc `{{page}}` / `{{page-1}}` / `{{(page-1)*20}}` của nguồn
    /// Legado (biểu thức `{{…}}` có nhắc tới `page`).
    nonisolated static func hasPagePlaceholder(_ input: String) -> Bool {
        input.contains("{0}") || input.range(of: #"\{\{[^}]*page"#, options: .regularExpression) != nil
    }

    /// Con trỏ nối trang cho feed video ngắn dọc (reels, `ShortFeedLaunch.list(continuation:)`), **chỉ đọc**: trang kế
    /// (`currentPage + 1`) + `data2` của trang vừa tải. Theo luật đi tiếp của `ShortFeedPager`, **không** theo `canLoadMore`
    /// (luật `>= 10` mục / trang không hợp feed — trang short hay ít mục):
    /// - còn token khác rỗng và khác token vừa gửi ⇒ nối bằng token;
    /// - không token nhưng `input` có chỗ cắm số trang và trang vừa tải có mục ⇒ nối bằng số trang (`token: nil`);
    /// - còn lại (chưa có trang nào, hết trang, token lặp, mục khám phá Legado — feed không làm Legado) ⇒ `nil`.
    var shortFeedCursor: ShortFeedPageSource? {
        guard !novels.isEmpty, scriptFileName != SourceRuntime.legadoExploreScriptName else { return nil }
        let page = currentPage + 1
        if let token = ExtensionHostResolver.nonEmpty(nextPageUrl) {
            guard token != loadedPageToken else { return nil }
            return .listScript(script: scriptFileName, input: input, page: page, token: token)
        }
        guard nextPageUrl == nil, loadedPageHadResults, Self.hasPagePlaceholder(input) else { return nil }
        return .listScript(script: scriptFileName, input: input, page: page, token: nil)
    }

    func loadInitial() async {
        await load(page: 1)
    }

    func loadMore() async {
        guard !isLoadingMore, !isLoading, loadMoreError == nil else { return }
        await load(page: currentPage + 1)
    }

    /// Nút "Thử lại" ở chân danh sách: xoá lỗi, tính lại lượt tự thử từ đầu.
    func retryLoadMore() async {
        loadMoreError = nil
        loadMoreErrorLink = nil
        retryCount = 0
        await loadMore()
    }

    func reload() async {
        await load(page: 1)
    }

    /// Bộ lọc vừa áp dụng: bỏ danh sách đang có (màn về khung chờ ⇒ lên đầu danh sách) rồi tải lại trang 1 bằng
    /// `configJson` mới — kể cả khi người dùng đang ở trang 2 trở đi.
    func reset(configJson: String) async {
        self.configJson = configJson
        generation &+= 1
        novels = []
        nextPageUrl = nil
        loadedPageToken = nil
        loadedPageHadResults = false
        currentPage = 1
        canLoadMore = false
        isLoadingMore = false
        loadMoreError = nil
        loadMoreErrorLink = nil
        await load(page: 1)
    }

    private func load(page: Int) async {
        let loadGeneration = generation
        if page == 1 {
            isLoading = true
            errorMessage = ""
            errorLink = nil
            loadMoreError = nil
            loadMoreErrorLink = nil
            retryCount = 0
        } else {
            isLoadingMore = true
        }

        do {
            // Danh sách đang hiện cho người dùng ⇒ nguồn Legado được mở trình duyệt / hỏi mã xác minh khi trang bắt xác minh.
            let (path, download, script, itemInput, config) = (localPath, downloadUrl, scriptFileName, input, configJson)
            let pageUrl = page == 1 ? nil : nextPageUrl
            let (results, nextPage) = try await SourceRuntime.userInitiated {
                try await SourceRuntime.shared.executeCustomScript(
                    localPath: path,
                    downloadUrl: download,
                    scriptFileName: script,
                    input: itemInput,
                    page: page,
                    pageUrl: pageUrl,
                    configJson: config
                )
            }
            guard loadGeneration == generation else { return }

            let unique = filterAndDeduplicate(results)
            var addedCount = unique.count
            if page == 1 {
                novels = unique
            } else {
                // Dựng lại tập khoá **mỗi trang**, không giữ thành biến state: `reload()` gán thẳng
                // `novels = unique`, một `Set` sống qua lần đó sẽ nuốt im lặng mọi kết quả trùng khoá cũ.
                // O(tổng mục) mỗi trang thay cho O(mục mới × tổng mục) của `contains(where:)`.
                let existingKeys = Set(novels.map { normalizeLink($0.link) })
                let newUnique = unique.filter { !existingKeys.contains(normalizeLink($0.link)) }
                novels.append(contentsOf: newUnique)
                addedCount = newUnique.count
            }

            nextPageUrl = nextPage
            loadedPageToken = pageUrl
            loadedPageHadResults = !results.isEmpty
            currentPage = page
            if scriptFileName == SourceRuntime.legadoExploreScriptName {
                // Mục khám phá Legado: chỉ tin `nextPage` của runtime (đã xét chỗ cắm trang), và dừng khi trang không thêm
                // mục mới — trang web bỏ qua số trang sẽ trả lại đúng trang cũ, không được tải mãi.
                canLoadMore = nextPage != nil && addedCount > 0
            } else if pagesByTokenOnly {
                // Danh sách diễn đàn / tin tức: không đòi ≥ 10 mục / trang, dừng khi trang không thêm mục mới (chân danh sách
                // cũng không xoay mãi vì số mục đứng yên).
                canLoadMore = addedCount > 0 && (nextPage != nil || Self.hasPagePlaceholder(input))
            } else {
                canLoadMore = results.count >= 10 && (nextPage != nil || Self.hasPagePlaceholder(input))
            }
            isLoading = false
            isLoadingMore = false
            retryCount = 0
        } catch is CancellationError {
            // Lượt tải bị huỷ (rời màn, đổi nguồn) không phải lỗi: không ghi `❌`, không hiện thông báo, không tự thử lại.
            isLoading = false
            isLoadingMore = false
        } catch {
            guard loadGeneration == generation else { return }
            AppLogger.shared.log("❌ [PaginatedNovelLoader] load page \(page) error: \(error.localizedDescription)")
            if page == 1 {
                errorMessage = error.localizedDescription
                // URL mục (`input`) có thể là mẫu `{0}` / từ khoá trần ⇒ `SourceErrorLink` tự loại, dùng `source` nguồn.
                let sourceUrl = ExtensionHostResolver.sourceUrl(localPath: localPath)
                errorLink = SourceErrorLink.resolve(from: error, fallbacks: [input, sourceUrl], host: sourceUrl)
                isLoading = false
                canLoadMore = false
            } else if retryCount < 3 {
                // Giữ `isLoadingMore` trong lúc chờ: chân danh sách vẫn xoay và lượt cuộn tới không nạp chồng.
                retryCount += 1
                AppLogger.shared.log("🔄 Tự động tải lại trang \(page) (Lần thử \(retryCount))...")
                Task {
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    guard loadGeneration == generation else { return } // đã áp bộ lọc mới trong lúc chờ
                    await load(page: page)
                }
            } else {
                isLoadingMore = false
                let sourceUrl = ExtensionHostResolver.sourceUrl(localPath: localPath)
                loadMoreErrorLink = SourceErrorLink.resolve(from: error, fallbacks: [nextPageUrl, input, sourceUrl], host: sourceUrl)
                loadMoreError = error.localizedDescription
            }
        }
    }
}
