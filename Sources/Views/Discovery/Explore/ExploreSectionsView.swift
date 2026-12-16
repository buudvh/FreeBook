import SwiftUI

/// Trang chính của Khám phá khi tiện ích khai script `explore`: các section (banner, hàng ngang, lưới, danh sách,
/// xếp hạng, chip) ở tab "Trang chủ" **đứng đầu**, các tab `home` và `genre` vẫn giữ — cố ý khác hợp đồng extension
/// (khai cả hai thì `explore` thắng), xem `DiscoveryView.fetchCatalog`.
///
/// - Tự giữ trạng thái tải / lỗi / rỗng và kéo-để-làm-mới.
/// - Điều hướng đẩy lên `DiscoveryView` qua hai callback, dùng chung route chi tiết và màn danh sách phân trang
///   (`CategoryNovelsListView`) với các tab cũ.
/// - Item không có action ⇒ chi tiết theo `link`; action `detail` ⇒ chi tiết theo `input`; action `list` ⇒ màn danh
///   sách; action lạ ⇒ không làm gì. Phim / âm thanh / chủ đề / bài báo mở thẳng màn của nó qua `onSelectNovel` (router).
/// - Item `short` (mở bằng `link` hoặc action `detail`) của tiện ích video ⇒ **feed video ngắn dọc** (hợp đồng "Short
///   video feed"): hàng chờ = item `short` của section, nối tiếp các trang của section tự nạp (nếu cuộn tiếp được) rồi
///   danh sách `more` kiểu `list` từ trang 1 (`ShortFeedLaunch.exploreContinuations`) — `openShortFeed(_:in:items:token:)`.
struct ExploreSectionsView: View {
    /// Script giả đánh dấu tab "Trang chủ" dạng section trong `homeItems` của `DiscoveryView`.
    private static let tabScript = "__explore__"

    /// Tab đứng trước các tab `home`. `input` là nonce: mỗi lượt `DiscoveryView.loadDiscoveryData` cho id mới nên
    /// trang được dựng lại và tải lại (đổi cấu hình tiện ích, `extensionDidUpdate`).
    static func makeTab() -> CategoryResult {
        CategoryResult(title: "Trang chủ", input: UUID().uuidString, script: tabScript)
    }

    static func isTab(_ category: CategoryResult) -> Bool {
        category.script == tabScript
    }

    let ext: Extension
    let textStore: ExtensionTextTranslationStore
    let onSelectNovel: (ExtensionItemResult) -> Void
    let onSelectCategory: (CategoryResult) -> Void
    /// Trang khám phá của tab / thể loại `type: "explore"` hoặc action `explore` (`script` `execute(input)`); `nil` = `explore.js`.
    var page: CategoryResult? = nil

    /// Container cho ⋮ "Thêm vào playlist / Thêm vào kệ" của item nguồn âm thanh / phim.
    @Environment(\.modelContext) private var modelContext
    @State private var sections: [ExploreSection] = []
    @State private var isLoading = false
    @State private var hasLoaded = false
    @State private var errorMessage = ""
    /// Link "Mở link lỗi" của `errorMessage` — gán/xoá cùng chỗ với chữ lỗi.
    @State private var errorLink: SourceErrorLink? = nil
    @State private var openingErrorLink: SourceErrorLink? = nil
    /// Referer dự phòng cho bìa: `source` của tiện ích (bản cài → `plugin.json`). Tính một lần trước lượt tải đầu.
    @State private var sourceHost: String? = nil

    var body: some View {
        // Cỡ bố cục theo loại nguồn; đọc trong `body` nên chỉnh ở sheet "Kiểu hiển thị" là trang vẽ lại ngay.
        let sizeScope = BookListLayoutScope(kind: SearchExtensionScopePolicy.kind(of: ext))
        let context = ExploreRenderContext(
            sourceHost: sourceHost,
            textStore: textStore,
            sizes: ExploreLayoutSizePreferences.shared.sizes(for: sizeScope),
            onSelect: { handleTap($0) },
            playlist: PlaylistListAddContext.make(packageId: ext.packageId, sourceName: ext.name, modelContainer: modelContext.container),
            packageId: ext.packageId,
            loadSection: { [ext] section, page in
                try await ExtensionManager.shared.exploreSectionPage(
                    localPath: ext.localPath, downloadUrl: ext.downloadUrl, configJson: ext.configJson,
                    section: section, page: page
                )
            },
            onSelectInSection: { item, section, items, token in
                if openShortFeed(item, in: section, items: items, token: token) { return }
                handleTap(item)
            }
        )
        ScrollView(.vertical, showsIndicators: false) {
            if sections.isEmpty {
                if isLoading || !hasLoaded {
                    skeleton
                } else {
                    statusView
                }
            } else {
                LazyVStack(alignment: .leading, spacing: 24) {
                    ForEach(sections) { section in
                        ExploreSectionView(section: section, context: context, onSelectMore: { more in
                            openList(more, fallbackTitle: section.title)
                        }, isLast: section.id == sections.last?.id)
                    }
                }
                .padding(.vertical, 12)
            }
        }
        .refreshable {
            await load()
        }
        .task {
            await loadIfNeeded()
        }
        // Đóng trình duyệt "Mở link lỗi" ⇒ chép cookie rồi tải lại (lần xuất hiện lại không tự tải: `hasLoaded`).
        .errorLinkBrowser(link: $openingErrorLink, packageId: ext.packageId) {
            Task { await load() }
        }
    }

    // MARK: - Trạng thái

    private var statusView: some View {
        let isError = !errorMessage.isEmpty
        return VStack(spacing: 14) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "square.stack.3d.up.slash")
                .font(.system(size: 44))
                .foregroundColor(isError ? .orange : .secondary)
            Text(isError ? errorMessage : "Tiện ích chưa trả về mục khám phá nào")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            if isError {
                ErrorLinkCaption(link: errorLink)
                    .padding(.horizontal, 24)
            }
            HStack(spacing: 10) {
                Button("Thử lại") {
                    Task { await load() }
                }
                .buttonStyle(.bordered)
                if isError {
                    ErrorLinkButton(link: errorLink, presenting: $openingErrorLink, style: .bordered)
                }
            }
            if isError {
                EncryptedDNSRetryButton(link: errorLink, packageId: ext.packageId) {
                    Task { await load() }
                }
                .padding(.horizontal, 24)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }

    private var skeleton: some View {
        VStack(alignment: .leading, spacing: 22) {
            SkeletonView(width: nil, height: 190)
                .padding(.horizontal, 16)
            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 10) {
                    SkeletonView(width: 150, height: 18)
                    HStack(spacing: 12) {
                        ForEach(0..<3, id: \.self) { _ in
                            SkeletonView(width: 100, height: 150)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .clipped()
                }
                .padding(.horizontal, 16)
            }
        }
        .padding(.vertical, 12)
    }

    // MARK: - Tải

    /// Trang xuất hiện (kể cả khi vuốt qua lại giữa các tab): chỉ tải khi chưa có kết quả.
    @MainActor
    private func loadIfNeeded() async {
        // Bìa chỉ vẽ sau khi có section nên gán ở đây là kịp cho lượt tải bìa đầu tiên.
        if sourceHost == nil {
            sourceHost = ExtensionHostResolver.sourceUrl(localPath: ext.localPath)
        }
        guard !hasLoaded else { return }
        await load()
    }

    /// Lượt đầu và kéo-để-làm-mới. Làm mới lỗi khi đã có nội dung ⇒ giữ nội dung cũ, chỉ báo toast.
    /// Bị huỷ giữa chừng (rời trang) ⇒ không ghi lỗi; lần xuất hiện sau tải lại.
    @MainActor
    private func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let loaded: [ExploreSection]
            if let page {
                loaded = try await ExtensionManager.shared.exploreScript(
                    localPath: ext.localPath, downloadUrl: ext.downloadUrl, configJson: ext.configJson,
                    script: page.script, input: page.input
                )
            } else {
                loaded = try await ExtensionManager.shared.explore(
                    localPath: ext.localPath,
                    downloadUrl: ext.downloadUrl,
                    configJson: ext.configJson
                )
            }
            sections = loaded
            errorMessage = ""
            errorLink = nil
            hasLoaded = true
        } catch {
            if error is CancellationError || Task.isCancelled { return }
            hasLoaded = true
            if sections.isEmpty {
                errorMessage = error.localizedDescription
                errorLink = SourceErrorLink.resolve(from: error, fallbacks: [ext.sourceUrl, sourceHost])
            } else {
                ToastManager.shared.show(message: "Không làm mới được trang khám phá", type: .error)
            }
        }
    }

    // MARK: - Điều hướng

    private func handleTap(_ item: ExploreItem) {
        guard let action = item.action else {
            openDetail(item, url: item.link)
            return
        }
        switch action.kind {
        case .detail:
            // `input` là URL item; rỗng thì dùng `link`.
            let input = action.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? item.link : action.input
            openDetail(item, url: input)
        case .list:
            openList(action, fallbackTitle: item.name)
        case .explore:
            openList(action, fallbackTitle: item.name, type: "explore")
        case .unsupported:
            AppLogger.shared.log("⚠️ [ExploreSectionsView] Bỏ qua action kiểu '\(action.rawType)' của mục \(item.name)")
        }
    }

    /// Item `short` của tiện ích video ⇒ feed dọc với hàng chờ của section chứa nó; `false` ⇒ không phải item `short` mở chi
    /// tiết được (action `list` / `explore`, link rỗng…) hoặc tiện ích không phải loại video — chỗ gọi xử lý như cũ.
    private func openShortFeed(_ item: ExploreItem, in section: ExploreSection, items: [ExploreItem], token: String?) -> Bool {
        guard ContentDetailRouter.isShortFeedItem(itemType: item.type, packageId: ext.packageId),
              let launch = ShortFeedLaunch.explore(
                  items: items,
                  tapped: item,
                  packageId: ext.packageId,
                  sourceName: ext.name,
                  continuations: ShortFeedLaunch.exploreContinuations(section: section, sectionToken: token),
                  configJson: ext.configJson
              ) else { return false }
        ContentDetailRouter.openShortFeed(launch, modelContainer: modelContext.container)
        return true
    }

    private func openDetail(_ item: ExploreItem, url: String) {
        guard !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        onSelectNovel(ExploreRenderContext.listItem(item, detailUrl: url))
    }

    private func openList(_ action: ExploreAction, fallbackTitle: String, type: String? = nil) {
        guard let script = ExtensionHostResolver.nonEmpty(action.script) else {
            AppLogger.shared.log("⚠️ [ExploreSectionsView] Action list thiếu script: \(fallbackTitle)")
            return
        }
        let title = ExtensionHostResolver.nonEmpty(action.name) ?? ExtensionHostResolver.nonEmpty(fallbackTitle) ?? "Danh sách"
        onSelectCategory(CategoryResult(title: title, input: action.input, script: script, type: type))
    }
}
