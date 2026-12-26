import SwiftUI

/// Sheet "Tất cả tập" của màn xem (nửa màn / toàn màn, vuốt xuống để đóng), hai kiểu hiển thị chọn bằng nút đổi kiểu
/// (`VideoEpisodeLayoutMode`, nhớ theo tiện ích `packageId`, dùng chung với panel tập khi xem toàn màn):
/// - **Lưới** (mặc định): tiêu đề "Danh sách tập (N)" + nút đổi kiểu, chip nhóm + lưới **6 cột** (`VideoEpisodeGridView`).
/// - **Danh sách**: panel Mục lục như mục lục truyện (`VideoEpisodeListView`) — nút đổi kiểu đứng trước ↓↑.
///
/// Tập đã tải có dấu ⬇ (`VideoOfflineLibrary` theo phim của màn xem — cờ `isCached` của `ChapterStore` không đúng cho
/// video). Chạm tập ⇒ đóng sheet (nơi gọi), phát tập đó; khung phim vẫn phát phía trên suốt lúc mở. Nhấn giữ tập (khi có
/// `playlistAlbum`) ⇒ "Thêm vào playlist" — sheet `PlaylistAddSheet` mở chồng lên sheet này.
///
/// Bản tải (1.3.1366, anh Bửu duyệt mockup "Tập đã tải" — khuôn mục lục Reader): có `watchModel` và phim không nhập từ file
/// ⇒ nút 📁 ở đầu sheet (cạnh nút đổi kiểu) mở màn "Tập đã tải" (`DownloadedChaptersView`, nền đen) và nút "Tải xuống N tập"
/// ở đáy (`VideoEpisodeDownloadBar`) mở sheet tải nhiều tập như viên "Tải" của màn xem. Cả hai do màn xem
/// (`VideoWatchRoutes`) giữ cờ + trình bày (`ChildSheet`, `videoEpisodeChildSheet` — "Tập đã tải" 1.3.1370, sheet tải
/// 1.3.1374; cùng lỗi "mở lên rồi tự đóng" của mục lục truyện tranh 1.3.1369 / 1.3.1374 khi cờ nằm trong sheet này).
struct VideoWatchEpisodeSheet: View {
    let episodes: [VideoPlaybackSession.Episode]
    let currentIndex: Int
    let bookId: String
    /// Tiện ích của phim — kiểu Lưới / Danh sách nhớ theo id này.
    let packageId: String
    /// Phim của màn xem — có ⇒ nhấn giữ tập thêm được vào playlist.
    let playlistAlbum: PlaylistAlbumInfo?
    /// Model của màn xem — có ⇒ nút 📁 "Tập đã tải" + nút tải ở đáy (cần tra / tạo `Book` của phim).
    let watchModel: VideoWatchModel?
    let onSelect: (VideoPlaybackSession.Episode) -> Void
    /// Nút 📁 / "Tải xuống N tập": nơi gọi giữ cờ + trình bày sheet con — cờ nằm trong sheet này thì sheet con mở lên rồi
    /// tự đóng.
    let onOpenChildSheet: (ChildSheet) -> Void

    @State private var layout: VideoEpisodeLayoutMode
    @State private var playlistRequest: PlaylistAddRequest? = nil
    @State private var isPreparingDownload = false
    /// Lượt tạo `Book` cho sheet tải — đóng sheet này thì huỷ, không mở sheet tải khi không còn ai chờ.
    @State private var downloadTask: Task<Void, Never>? = nil

    init(
        episodes: [VideoPlaybackSession.Episode],
        currentIndex: Int,
        bookId: String,
        packageId: String,
        playlistAlbum: PlaylistAlbumInfo? = nil,
        watchModel: VideoWatchModel? = nil,
        onSelect: @escaping (VideoPlaybackSession.Episode) -> Void,
        onOpenChildSheet: @escaping (ChildSheet) -> Void = { _ in }
    ) {
        self.episodes = episodes
        self.currentIndex = currentIndex
        self.bookId = bookId
        self.packageId = packageId
        self.playlistAlbum = playlistAlbum
        self.watchModel = watchModel
        self.onSelect = onSelect
        self.onOpenChildSheet = onOpenChildSheet
        _layout = State(initialValue: VideoEpisodeLayoutMode.load(packageId: packageId))
    }

    private var playableCount: Int { episodes.filter { !$0.isSection }.count }

    /// Nút 📁 + nút tải ở đáy: có model màn xem và phim có nguồn (phim nhập từ file không tải / không xoá bản tải).
    private var managesDownloads: Bool {
        watchModel != nil && !LocalMediaPackage.isLocalMedia(packageId: packageId)
    }

    private var downloadedIndexes: Set<Int> {
        VideoOfflineLibrary.shared.summary(bookId: bookId).completedEpisodes
    }

    var body: some View {
        VStack(spacing: 0) {
            content
            if managesDownloads {
                VideoEpisodeDownloadBar(
                    bookId: bookId,
                    episodes: episodes,
                    isPreparing: isPreparingDownload,
                    onDownload: openDownload
                )
            }
        }
        .onAppear { VideoOfflineLibrary.shared.refresh(bookId: bookId) }
        .onDisappear { downloadTask?.cancel() }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        // Cao vừa nội dung (1.3.1209, anh Bửu: "sửa luôn tất cả sheet … lần sau mở thẳng theo chiều cao"; trước mở nửa
        // màn) — khoá + chiều cao lần đầu ở `sheetHeight`; phim nhiều tập (dài hơn màn) giữ nửa màn như cũ.
        .modifier(SheetHeight(key: sheetHeight.key, fallback: sheetHeight.fallback))
        .presentationDragIndicator(.visible)
        .glassPremeasuredSheet(item: $playlistRequest, key: "Thêm vào playlist") { presentedItem in PlaylistAddSheet(request: presentedItem) }
    }

    // MARK: - Bản tải

    /// Màn "Tập đã tải". Phim chưa từng lưu (chưa có `Book`) thì chưa có bản tải nào.
    private func openDownloadedEpisodes() {
        guard let book = watchModel?.fetchBook() else {
            ToastManager.shared.show(message: "Phim chưa có tập nào đã tải", type: .info)
            return
        }
        onOpenChildSheet(.downloadedEpisodes(book))
    }

    /// Sheet tải nhiều tập — phim chưa lưu thì tạo trên kệ như viên "Tải" của màn xem (`bookForDownload`).
    private func openDownload() {
        guard let watchModel, !isPreparingDownload else { return }
        isPreparingDownload = true
        downloadTask = Task {
            defer { isPreparingDownload = false }
            let book = await watchModel.bookForDownload()
            guard !Task.isCancelled else { return }
            if let book {
                onOpenChildSheet(.download(book))
            } else {
                ToastManager.shared.show(message: "Chưa tải xong danh sách tập, thử lại sau giây lát.", type: .error)
            }
        }
    }

    private func downloadedEpisodesButton(alignment: Alignment) -> some View {
        VideoPlayerIconButton(
            systemName: "folder",
            label: "Tập đã tải",
            width: HeaderButtonMetrics.pairIconWidth,
            alignment: alignment,
            action: openDownloadedEpisodes
        )
    }

    /// Khoá nhớ chiều cao + chiều cao lần đầu (1.3.1209, tính theo phần tử; N tính trên mọi tập — có nhóm thì chỉ hiện một
    /// nhóm, phần dư bù cho hàng chip nhóm). Khoá theo số hàng / số tập để phim ít tập và phim nhiều tập không dùng chung
    /// một số đã nhớ (kiểu đang chọn lúc mở; bộ nấc dựng một lần ở lượt vẽ đầu).
    /// - Lưới: lề 20 · hàng tiêu đề 38 · cách 14 · N hàng × 46 + (N − 1) × 7 (6 cột) · lề 20 · vạch home 34.
    /// - Danh sách: lề 16 · đầu panel mục lục 104 · N tập × 36 · lề dưới 16 · vạch home 34.
    /// - Nút tải ở đáy (1.3.1366, `managesDownloads`): + 8 + 44 + 12 = 64, khoá thêm " · nút tải" để số đã nhớ cũ (không có
    ///   nút) không dùng lại.
    /// Quá 12 hàng lưới / 16 tập ⇒ dài hơn màn ⇒ `fallback == nil` ⇒ giữ nửa màn như trước (`.fittedSheet` sẽ nhớ số đo dài
    /// hơn màn ⇒ toàn màn mãi, trái ý anh Bửu "chỉ làm các sheet không hiển thị full màn hình").
    private var sheetHeight: (key: String, fallback: CGFloat?) {
        let bar: CGFloat = managesDownloads ? 64 : 0
        let suffix = managesDownloads ? " · nút tải" : ""
        switch layout {
        case .grid:
            let rows = (playableCount + 5) / 6
            guard rows <= 12 else { return ("Tất cả tập phim · lưới · nhiều tập", nil) }
            return ("Tất cả tập phim · lưới · \(rows) hàng\(suffix)", CGFloat(126 + rows * 46 + max(rows - 1, 0) * 7) + bar)
        case .list:
            guard playableCount <= 16 else { return ("Tất cả tập phim · danh sách · nhiều tập", nil) }
            return ("Tất cả tập phim · danh sách · \(playableCount) tập\(suffix)", CGFloat(170 + playableCount * 36) + bar)
        }
    }

    /// Cao vừa nội dung khi biết chiều cao lần đầu; không thì nửa màn + kéo lên toàn màn (như trước 1.3.1209).
    private struct SheetHeight: ViewModifier {
        let key: String
        let fallback: CGFloat?

        @ViewBuilder
        func body(content: Content) -> some View {
            if let fallback {
                content.fittedSheet(key, fallbackHeight: fallback)
            } else {
                content.presentationDetents([.medium, .large])
            }
        }
    }

    /// `nil` khi không có phim để dựng mục (lưới / danh sách không hiện mục "Thêm vào playlist").
    private var addToPlaylist: ((VideoPlaybackSession.Episode) -> Void)? {
        guard let album = playlistAlbum else { return nil }
        return { episode in
            playlistRequest = PlaylistItemMapper.addRequest(episode: episode, album: album)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch layout {
        case .grid:
            gridContent
        case .list:
            VideoEpisodeListView(
                episodes: episodes,
                currentIndex: currentIndex,
                downloadedIndexes: downloadedIndexes,
                showsTOCHeader: true,
                onSelect: onSelect,
                onAddToPlaylist: addToPlaylist,
                // Đứng trước ↓↑ (không phải nút ngoài cùng) ⇒ icon giữa khung; 📁 đứng liền trước (cụm nút cách 2pt).
                accessory: {
                    HStack(spacing: HeaderButtonMetrics.pairSpacing) {
                        if managesDownloads {
                            downloadedEpisodesButton(alignment: .center)
                        }
                        layoutButton(alignment: .center)
                    }
                }
            )
            .padding(.top, 16)
        }
    }

    private var gridContent: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Lưới header chung: tiêu đề 22pt đậm không co chữ, nút ngoài cùng canh icon vào lề.
                    HStack(spacing: 6) {
                        Text("Danh sách tập (\(playableCount))")
                            .font(.system(size: HeaderMetrics.rowTitleFontSize, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 4)
                        HStack(spacing: HeaderButtonMetrics.pairSpacing) {
                            if managesDownloads {
                                downloadedEpisodesButton(alignment: .center)
                            }
                            layoutButton(alignment: .trailing)
                        }
                    }
                    .padding(.horizontal, HeaderMetrics.horizontalMargin)
                    VideoEpisodeGridView(
                        episodes: episodes,
                        currentIndex: currentIndex,
                        columnCount: 6,
                        downloadedIndexes: downloadedIndexes,
                        onSelect: onSelect,
                        onAddToPlaylist: addToPlaylist
                    )
                }
                .padding(.vertical, 20)
            }
            .onAppear {
                if episodes.contains(where: { $0.index == currentIndex && !$0.isSection }) {
                    proxy.scrollTo(currentIndex, anchor: .center)
                }
            }
        }
    }

    /// Đổi Lưới ⇄ Danh sách và nhớ cho tiện ích của phim. Icon = kiểu sẽ chuyển sang. `alignment` = canh icon trong khung:
    /// `.trailing` khi là nút ngoài cùng của hàng tiêu đề (kiểu Lưới).
    private func layoutButton(alignment: Alignment) -> some View {
        VideoPlayerIconButton(
            systemName: layout.toggleSymbolName,
            label: layout.toggleAccessibilityLabel,
            alignment: alignment
        ) {
            layout = layout.toggled
            VideoEpisodeLayoutMode.save(layout, packageId: packageId)
        }
    }
}

extension VideoWatchEpisodeSheet {

    /// Sheet con mở từ sheet "Tất cả tập" — màn xem giữ cờ (`VideoWatchRoutes`), trình bày qua
    /// `videoEpisodeChildSheet`.
    enum ChildSheet: Identifiable {
        /// Nút 📁 "Tập đã tải" (1.3.1370).
        case downloadedEpisodes(Book)
        /// Nút "Tải xuống N tập" ⇒ `TaskOptionsSheet` (1.3.1374).
        case download(Book)

        var id: String {
            switch self {
            case .downloadedEpisodes(let book): return "downloaded|\(book.bookId)"
            case .download(let book): return "download|\(book.bookId)"
            }
        }
    }
}

extension View {

    /// Sheet con phủ lên sheet "Tất cả tập" (sheet đó đứng yên): màn "Tập đã tải" nền đen, hoặc sheet tải nhiều tập
    /// (`TaskOptionsSheet`, nền kính). Gắn ở **gốc nội dung** sheet "Tất cả tập", cờ giữ ở `VideoWatchRoutes` (ngoài
    /// cây của sheet đó) — 1.3.1370, anh Bửu: "Sửa luôn phim đi" sau lỗi "mở lên rồi tự đóng" của mục lục truyện tranh
    /// (1.3.1369); 1.3.1374 thêm sheet tải (anh Bửu: "sheet tải của truyện tranh cũng bị lỗi tự đóng khi mở từ mục lục" —
    /// sheet "Tất cả tập" cùng khuôn: cờ trong sheet tự ép `.preferredColorScheme(.dark)`). Sheet con mới thêm case vào
    /// `VideoWatchEpisodeSheet.ChildSheet`. Đừng ép `.preferredColorScheme` ở đây: sheet "Tất cả tập" đã tối, sheet con
    /// thừa hưởng; phần hệ thống trong màn chỉ cần `environment(\.colorScheme)`. Log `📁 [VideoEpisodes]`.
    @MainActor
    func videoEpisodeChildSheet(item: Binding<VideoWatchEpisodeSheet.ChildSheet?>) -> some View {
        sheet(item: item) { child in
            switch child {
            case .downloadedEpisodes(let book):
                DownloadedChaptersView(book: book, palette: .reader(.dark), background: .black)
                    .environment(\.colorScheme, .dark)
                    .presentationDetents([.fraction(0.88)])
                    .presentationDragIndicator(.visible)
                    .onAppear { AppLogger.shared.log("📁 [VideoEpisodes] Mở Tập đã tải") }
                    .onDisappear { AppLogger.shared.log("📁 [VideoEpisodes] Đóng Tập đã tải") }
            case .download(let book):
                TaskOptionsSheet(book: book, taskType: .download)
                    .appGlassSheet()
                    .onAppear { AppLogger.shared.log("📁 [VideoEpisodes] Mở sheet tải") }
                    .onDisappear { AppLogger.shared.log("📁 [VideoEpisodes] Đóng sheet tải") }
            }
        }
    }
}
