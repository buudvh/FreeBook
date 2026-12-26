import SwiftUI

/// Trình bày mọi sheet của phần dưới khung phim ở **gốc** `VideoPlayerScreen` (cờ ở `VideoWatchRoutes`, xem lý do ở đó):
/// Tất cả tập, Tải, Đổi nguồn, Chia sẻ, Tất cả bình luận, Thông tin phim, Chọn bộ sưu tập, Thêm vào playlist.
struct VideoWatchSheetsModifier: ViewModifier {
    @Bindable var routes: VideoWatchRoutes
    /// `nil` khi màn mở bằng lối cũ (không có phần dưới của màn xem).
    let model: VideoWatchModel?
    let session: VideoPlaybackSession
    let onExit: (VideoWatchExit) -> Void

    /// Sheet đo trước (1.3.1196) không thừa hưởng environment ⇒ truyền context cho `@Query` của sheet chọn bộ sưu tập.
    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content
            .sheet(item: $routes.sheet, onDismiss: sheetDidClose) { route in
                if let model {
                    VideoWatchRouteSheet(route: route, routes: routes, model: model, session: session)
                }
            }
            // Sheet đo trước nền đen (1.3.1199) — trượt lên đúng chiều cao ngay lần đầu.
            .premeasuredSheet(
                isPresented: $routes.showsInfo,
                key: "Thông tin phim",
                alwaysScrolls: true,
                onDismiss: openPendingGenre,
                background: { Color.black },
                content: { infoSheet }
            )
            .glassPremeasuredSheet(isPresented: $routes.showsCollectionPicker, key: "Chọn bộ sưu tập") {
                CollectionPickerSheet(bookId: routes.collectionPickerBookId)
                    .modelContext(modelContext)
            }
            .glassPremeasuredSheet(item: $routes.playlistRequest, key: "Thêm vào playlist") { request in
                PlaylistAddSheet(request: request)
            }
    }

    @ViewBuilder
    private var infoSheet: some View {
        if let model {
            let episodes = model.ownsSession ? session.episodes : model.episodes
            VideoWatchInfoSheet(
                model: model,
                episodeCount: episodes.filter { !$0.isSection }.count,
                onSelectGenre: { genre in
                    routes.pendingGenre = genre
                    routes.showsInfo = false
                }
            )
            .modifier(GlassPremeasuredSheetChrome())
        }
    }

    private func openPendingGenre() {
        guard let genre = routes.pendingGenre else { return }
        routes.pendingGenre = nil
        onExit(.openCategory(genre))
    }

    private func sheetDidClose() {
        routes.episodeChildSheet = nil
        guard routes.didChangeSource else { return }
        routes.didChangeSource = false
        onExit(.close)
    }
}
