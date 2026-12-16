import Foundation
import SwiftData

/// Nguồn feed của **phim ngắn nhiều tập** (detail trả `format: "short"` — plan reels đợt P6): mỗi trang là một tập
/// (`ShortFeedEntry.Target.episode`, bỏ dòng `section`), id `"#<chỉ số>@<link tập>"`.
///
/// - Hết tập ⇒ tự sang tập kế (`.advance`); tập cuối thì dừng.
/// - Tập + giây đang xem ghi qua `ShortDramaLibraryRecorder` (Lịch sử, tiến độ — `currentChapterIndex` = chỉ số tập trong
///   mục lục đủ, `currentChapterPage` = số giây). Hết tập (còn ≤ `endTolerance` giây) ⇒ ghi tập kế từ 0 (tập cuối: chính
///   nó từ 0), như trình phát phim — lần mở sau không tua tới cuối tập rồi nhảy luôn.
/// - Mở lại đúng giây: tập bắt đầu dùng giây đã lưu; tập đã xem dở trong lượt này mà trình phát bị bỏ (ra ngoài cửa sổ)
///   thì tua lại chỗ đã xem.
/// - Server: server đã nhớ của phim (`videoServer.<bookId>`, chỉ đọc — đổi ở màn xem phim), chưa có ⇒ track đầu.
/// - Lưu = lên Kệ (`ShortDramaLibraryRecorder.saveToShelf`, không gọi nguồn).
/// - Mục lục đọc từ máy ⇒ còn ≤ 3 tập thì làm mới mục lục **một lần** (`loadMore`): nguồn thêm tập ở cuối ⇒ nối vào feed
///   và ghi lại; đổi thứ tự / bớt tập ⇒ giữ bản đã lưu (như `VideoWatchModel`). Dựng nguồn: `+Prepare`.
@MainActor
final class ShortDramaFeedSource: ShortFeedSource {
    /// Còn chừng này giây là coi như hết tập.
    static let endTolerance: Double = 2

    let packageId: String
    let sourceName: String
    let endAction: ShortFeedModel.EndAction = .advance
    private(set) var canLoadMore: Bool

    let bookId: String
    let detailUrl: String
    let title: String
    let author: String
    let coverUrl: String
    let bookHost: String?
    let recorder: ShortDramaLibraryRecorder
    /// Mục lục đủ (kể cả `section`) — so khi làm mới.
    private var episodes: [VideoPlaybackSession.Episode]
    /// Giây mở lại theo id trang: tập bắt đầu = giây đã lưu; tập đã xem dở trong lượt này = giây đã xem.
    private var resumeSeconds: [String: Double]

    init(
        packageId: String,
        sourceName: String,
        bookId: String,
        detailUrl: String,
        title: String,
        author: String,
        coverUrl: String,
        bookHost: String?,
        episodes: [VideoPlaybackSession.Episode],
        refreshesTOC: Bool,
        recorder: ShortDramaLibraryRecorder
    ) {
        self.packageId = packageId
        self.sourceName = sourceName
        self.bookId = bookId
        self.detailUrl = detailUrl
        self.title = title
        self.author = author
        self.coverUrl = coverUrl
        self.bookHost = bookHost
        self.episodes = episodes
        self.recorder = recorder
        canLoadMore = refreshesTOC && !detailUrl.isEmpty
        resumeSeconds = [:]
    }

    // MARK: - Trang

    /// Các trang tập (bỏ `section`), đúng thứ tự mục lục.
    func entries(for list: [VideoPlaybackSession.Episode]) -> [ShortFeedEntry] {
        let referer = ExtensionHostResolver.nonEmpty(bookHost) ?? ShortFeedItemMapper.sourceHost(packageId: packageId) ?? ""
        return list.filter { !$0.isSection }.map { episode in
            ShortFeedEntry(
                id: "#\(episode.index)@\(episode.url)",
                name: title,
                cover: coverUrl,
                description: episode.title,
                author: author,
                coverReferer: referer,
                target: .episode(
                    index: episode.index,
                    title: episode.title,
                    url: episode.url,
                    host: ExtensionHostResolver.nonEmpty(episode.host) ?? bookHost ?? ""
                )
            )
        }
    }

    func setResumeSeconds(_ seconds: Double, for id: String) {
        resumeSeconds[id] = seconds
    }

    // MARK: - ShortFeedSource

    func loadMore() async -> [ShortFeedEntry] {
        guard canLoadMore else { return [] }
        canLoadMore = false
        guard let ext = ExtensionLibraryRepository.snapshot(packageId: packageId), !ext.localPath.isEmpty else { return [] }
        let snapshot = ExtensionExecutionSnapshot(
            packageId: ext.packageId, name: ext.name, localPath: ext.localPath, downloadUrl: ext.downloadUrl, configJson: ext.configJson
        )
        let context = SourceRuntimeContext(
            bookId: bookId,
            bookUrl: detailUrl,
            bookName: ExtensionHostResolver.nonEmpty(title),
            bookAuthor: ExtensionHostResolver.nonEmpty(author),
            isInteractive: false
        )
        do {
            let (chapters, _) = try await BookDetailLoader.shared.fetchFullTOC(
                snapshot: snapshot, url: detailUrl, host: ExtensionHostResolver.nonEmpty(bookHost) ?? ext.sourceUrl, context: context
            )
            let refreshed = VideoWatchModel.episodes(from: chapters)
            guard refreshed.count > episodes.count else { return [] }
            guard refreshed.map(\.url).starts(with: episodes.map(\.url)) else {
                AppLogger.shared.log("⚠️ [ShortDrama] Mục lục nguồn đổi thứ tự / bớt tập so với bản đã lưu (\(episodes.count) → \(refreshed.count) tập) ⇒ giữ bản đã lưu")
                return []
            }
            let added = Array(refreshed.dropFirst(episodes.count))
            episodes = refreshed
            recorder.adoptRefreshedTOC(VideoWatchModel.metadata(from: chapters))
            AppLogger.shared.log("🎬 [ShortDrama] Nguồn có thêm \(added.count) tập ⇒ nối vào feed")
            return entries(for: added)
        } catch {
            // `BookDetailLoader` / `ExtensionManager` đã log ❌ lỗi nguồn; feed vẫn chạy với mục lục trên máy.
            if !(error is CancellationError) {
                AppLogger.shared.log("⚠️ [ShortDrama] Làm mới mục lục lỗi, giữ bản trên máy: \(error.localizedDescription)")
            }
            return []
        }
    }

    func resolveRequest(for entry: ShortFeedEntry, onScreen: Bool) -> ShortFeedResolver.Request {
        ShortFeedResolver.Request(
            entry: entry,
            bookId: bookId,
            bookUrl: ExtensionHostResolver.nonEmpty(detailUrl),
            // Đọc mỗi lượt: đổi server ở màn xem phim (nút ⓘ) thì các tập nạp sau theo server mới.
            preferredServerTitle: ExtensionHostResolver.nonEmpty(UserDefaults.standard.string(forKey: "videoServer.\(bookId)")),
            onScreen: onScreen
        )
    }

    func startSeconds(for entry: ShortFeedEntry) -> Double? {
        resumeSeconds[entry.id]
    }

    func noteProgress(_ entry: ShortFeedEntry, seconds: Double, duration: Double, isFinal: Bool) {
        guard case .episode(let index, let episodeTitle, _, _) = entry.target, seconds.isFinite else { return }
        if duration.isFinite, duration > 0, seconds >= duration - Self.endTolerance {
            resumeSeconds[entry.id] = nil
            if let next = episodes.first(where: { $0.index > index && !$0.isSection }) {
                recorder.record(episodeIndex: next.index, episodeTitle: next.title, seconds: 0, force: true)
            } else {
                recorder.record(episodeIndex: index, episodeTitle: episodeTitle, seconds: 0, force: true)
            }
            return
        }
        // Nhịp đầu trước khi tua tới giây đã lưu (0 s) không được đè tiến độ cũ.
        guard isFinal || seconds >= 1 else { return }
        resumeSeconds[entry.id] = seconds
        recorder.record(episodeIndex: index, episodeTitle: episodeTitle, seconds: Int(seconds), force: isFinal)
    }

    func isSaved(_ entry: ShortFeedEntry, in context: ModelContext) -> Bool {
        Self.fetchBook(bookId, in: context)?.isOnShelf == true
    }

    func save(_ entry: ShortFeedEntry, modelContainer: ModelContainer) async -> VideoWatchShelfAdder.Outcome {
        guard case .episode(let index, _, _, _) = entry.target else { return .failed("Không xác định được tập.") }
        return await recorder.saveToShelf(currentEpisodeIndex: index)
    }

    /// Nút ⓘ: màn xem phim của cả phim (giới thiệu, danh sách tập, bình luận…), mở đúng tập đang xem. Feed đang mở bên
    /// dưới ⇒ màn xem không chuyển ngược sang feed (`VideoWatchHandoffHost`).
    func watchRequest(for entry: ShortFeedEntry) -> VideoWatchRequest {
        var episodeIndex: Int?
        if case .episode(let index, _, _, _) = entry.target { episodeIndex = index }
        return VideoWatchRequest(
            packageId: packageId,
            detailUrl: detailUrl,
            sourceName: sourceName,
            host: bookHost,
            title: ExtensionHostResolver.nonEmpty(title),
            coverUrl: ExtensionHostResolver.nonEmpty(coverUrl),
            knownBookId: bookId,
            episodeIndex: episodeIndex
        )
    }

    func headerTitle(for entry: ShortFeedEntry, index: Int, total: Int) -> String? {
        "Tập \(index + 1)/\(total)"
    }
}
