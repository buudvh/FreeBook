import SwiftUI

/// Nội dung một sheet của `VideoWatchRoutes.Sheet`. View riêng (không phải closure của `.sheet`) để tự theo dõi model / phiên
/// phát: tập đang xem, danh sách tập đổi lúc sheet còn mở thì sheet vẽ lại tại chỗ.
struct VideoWatchRouteSheet: View {
    let route: VideoWatchRoutes.Sheet
    @Bindable var routes: VideoWatchRoutes
    let model: VideoWatchModel
    let session: VideoPlaybackSession

    private var ownsSession: Bool { model.ownsSession }

    var body: some View {
        switch route {
        case .allEpisodes:
            allEpisodes
                .appGlassSheet()
                .videoEpisodeChildSheet(item: $routes.episodeChildSheet)
        case .download(let book):
            TaskOptionsSheet(book: book, taskType: .download)
                .appGlassSheet()
        case .changeSource:
            changeSource
                .appGlassSheet()
        case .share(let url):
            ShareSheet(activityItems: [url])
                .presentationDetents([.medium, .large])
        case .comments(let category):
            comments(category)
                .appGlassSheet()
        }
    }

    private var allEpisodes: some View {
        VideoWatchEpisodeSheet(
            episodes: ownsSession ? session.episodes : model.episodes,
            currentIndex: ownsSession ? session.currentEpisodeIndex : (model.resumeEpisode?.index ?? -1),
            bookId: model.bookId,
            packageId: model.request.packageId,
            playlistAlbum: PlaylistItemMapper.album(of: model),
            watchModel: model,
            onSelect: { episode in
                routes.sheet = nil
                model.play(episodeIndex: episode.index)
            },
            onOpenChildSheet: { routes.openEpisodeChild($0) }
        )
    }

    private var changeSource: some View {
        NavigationStack {
            SearchView(
                activeExtensions: ExtensionLibraryRepository.shared.installed,
                selectedExtension: nil,
                initialSearchQuery: model.displayTitle,
                changeSourceTargetBook: model.fetchBook(),
                kindScopePackageId: model.request.packageId,
                onSourceChanged: {
                    routes.didChangeSource = true
                    routes.sheet = nil
                },
                isPresentedAsSheet: true
            )
        }
        .presentationDragIndicator(.visible)
    }

    private func comments(_ category: CategoryResult) -> some View {
        let ext = ExtensionLibraryRepository.shared.catalogExtension(packageId: model.request.packageId)
        return NavigationStack {
            AllCommentsView(
                category: category,
                localPath: ext?.localPath ?? "",
                downloadUrl: ext?.downloadUrl ?? "",
                configJson: ext?.configJson ?? "{}",
                isTranslationEnabled: model.isTranslationEnabled,
                host: ExtensionHostResolver.nonEmpty(model.host),
                extensionPackageId: model.request.packageId
            )
        }
        .presentationDragIndicator(.visible)
    }
}
