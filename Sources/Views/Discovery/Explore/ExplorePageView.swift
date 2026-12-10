import SwiftUI

/// Trang khám phá **đẩy vào** của thể loại `type: "explore"` hoặc action `explore` (hợp đồng vbook — vd ván HardForum mở
/// trang chuyên mục, PTT "熱門看板"): `ExploreSectionsView` chạy `script` `execute(input)`. Chạm item ⇒ router (phim / âm
/// thanh / chủ đề / bài báo mở thẳng) hoặc Chi tiết; action `list` ⇒ danh sách, action `explore` ⇒ một trang như này nữa.
struct ExplorePageView: View {
    let page: CategoryResult
    let ext: Extension

    @Environment(\.modelContext) private var modelContext
    @State private var textStore = ExtensionTextTranslationStore()
    @State private var selectedCategory: CategoryResult?
    @State private var showsCategory = false
    @State private var selectedNovel: ExtensionItemResult?

    var body: some View {
        ExploreSectionsView(
            ext: ext,
            textStore: textStore,
            onSelectNovel: open,
            onSelectCategory: { category in
                selectedCategory = category
                showsCategory = true
            },
            page: page
        )
        .backPageTitle(textStore.text(page.title, kind: .meta))
        .nsfwCoverContext(ExtensionNsfwCache.shared.isNsfw(ext))
        .task { refreshTextStore() }
        .onChange(of: TranslationDisplayRevision.shared.value) { _, _ in refreshTextStore() }
        .navigationDestination(isPresented: $showsCategory) {
            if let category = selectedCategory {
                if category.isExplore {
                    ExplorePageView(page: category, ext: ext)
                } else {
                    CategoryNovelsListView(
                        category: category,
                        extensionPackageId: ext.packageId,
                        localPath: ext.localPath,
                        downloadUrl: ext.downloadUrl,
                        configJson: ext.configJson,
                        sourceName: ext.name
                    )
                }
            }
        }
        .navigationDestination(item: $selectedNovel) { novel in
            BookDetailView(
                bookId: novel.link,
                extensionPackageId: ext.packageId,
                initialDetailUrl: novel.link,
                sourceName: ext.name,
                initialHost: novel.host
            )
        }
    }

    private func open(_ novel: ExtensionItemResult) {
        if ContentDetailRouter.openIfVideo(novel, packageId: ext.packageId, sourceName: ext.name,
                                           modelContainer: modelContext.container) { return }
        selectedNovel = novel
    }

    private func refreshTextStore() {
        let config = DiscoveryView.textStoreConfiguration(packageId: ext.packageId, isChineseSourceHint: ext.isChineseSource)
        textStore.update(options: config.options, request: config.request)
    }
}
