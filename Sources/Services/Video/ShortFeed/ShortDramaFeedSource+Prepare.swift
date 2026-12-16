import Foundation
import SwiftData

/// Dựng `ShortDramaFeedSource` cho một lượt mở (router từ danh sách, Kệ / Lịch sử, màn xem phim chuyển sang feed).
///
/// - Tập lấy **từ máy**: mục lục của `ChapterStore` khi đã có `Book` (chỉ số tập = chỉ số đã lưu — tiến độ, server đã nhớ,
///   bản tải đều theo nó), không thì mục lục đủ mà màn xem phim vừa tải (`BookContentLaunch.onlineChapters`, chỉ số = vị
///   trí trong mục lục). Không có cả hai ⇒ `nil`: chỗ gọi mở màn xem phim — màn đó tải mục lục, báo lỗi nếu có, rồi tự
///   chuyển sang feed (`VideoWatchHandoffHost`).
/// - Tập bắt đầu: tập của launch → tập đang xem của `Book` → tập đầu (bỏ `section`).
/// - Giây bắt đầu như `VideoPlaybackSession.initialResumeSeconds`: launch chỉ định giây (`>= 0`) ⇒ giây đó; còn lại ⇒ giây
///   đã lưu khi tập trùng tập đang xem của `Book` và quá 5 giây. Launch truyền âm (Chi tiết: đổi chỉ số tập nhưng giữ giây +
///   tên tập cũ) ⇒ so thêm tên tập.
extension ShortDramaFeedSource {
    struct Prepared {
        let source: ShortDramaFeedSource
        let entries: [ShortFeedEntry]
        let startId: String
    }

    /// Ngưỡng giây đã lưu mới tua tới (như `prepareForNewLoad` của trình phát phim).
    static let minimumResumeSeconds = 5

    static func prepare(launch: BookContentLaunch, modelContainer: ModelContainer) async -> Prepared? {
        let bookId = launch.bookId
        guard !bookId.isEmpty else { return nil }
        let context = modelContainer.mainContext
        var stored: [StoredChapterSnapshot] = []
        if fetchBook(bookId, in: context) != nil {
            do {
                stored = try await ChapterStore.shared.fetchOrderedTOC(bookId: bookId)
            } catch {
                AppLogger.shared.log("❌ [ShortDrama] Lỗi đọc mục lục đã lưu: \(error.localizedDescription)")
            }
        }
        // Đọc `Book` sau lượt chờ: lượt ghi khác (màn xem phim vừa dừng phiên) có thể đã đổi tiến độ.
        let book = fetchBook(bookId, in: context)
        let fromStore = book != nil && !stored.isEmpty
        let episodes: [VideoPlaybackSession.Episode]
        let chapters: [ChapterMetadataSnapshot]
        if fromStore {
            episodes = stored.map {
                VideoPlaybackSession.Episode(index: $0.index, title: $0.title, url: $0.url, host: $0.host ?? "", isSection: $0.isSection)
            }
            chapters = stored.map {
                ChapterMetadataSnapshot(title: $0.title, url: $0.url, index: $0.index, host: $0.host, isSection: $0.isSection)
            }
        } else if !launch.onlineChapters.isEmpty {
            episodes = VideoWatchModel.episodes(from: launch.onlineChapters)
            chapters = VideoWatchModel.metadata(from: launch.onlineChapters)
        } else {
            AppLogger.shared.log("🎬 [ShortDrama] Chưa có danh sách tập trên máy (bookId=\(bookId)) ⇒ để màn xem phim tải")
            return nil
        }
        let playable = episodes.filter { !$0.isSection }
        guard let firstEpisode = playable.first else {
            AppLogger.shared.log("❌ [ShortDrama] Mục lục chỉ có dòng section, không có tập để phát (bookId=\(bookId))")
            return nil
        }
        let start = playable.first { $0.index == launch.chapterIndex }
            ?? book.flatMap { book in playable.first { $0.index == book.currentChapterIndex } }
            ?? firstEpisode

        let item = ShortDramaLibraryRecorder.Item(
            bookId: bookId,
            packageId: launch.extensionPackageId,
            detailUrl: nonEmpty(book?.detailUrl) ?? launch.bookDetailUrl ?? "",
            title: nonEmpty(book?.title) ?? nonEmpty(launch.bookTitle) ?? "",
            author: nonEmpty(book?.author) ?? nonEmpty(launch.bookAuthor) ?? "",
            coverUrl: nonEmpty(book?.coverUrl) ?? nonEmpty(launch.bookCoverUrl) ?? "",
            desc: nonEmpty(book?.desc) ?? launch.bookDesc ?? "",
            sourceName: nonEmpty(book?.sourceName) ?? launch.bookSourceName ?? "",
            host: nonEmpty(book?.host) ?? nonEmpty(launch.host)
        )
        let recorder = ShortDramaLibraryRecorder(
            item: item, modelContainer: modelContainer, chapters: chapters, hasStoredTOC: fromStore
        )
        let source = ShortDramaFeedSource(
            packageId: item.packageId,
            sourceName: item.sourceName,
            bookId: bookId,
            detailUrl: item.detailUrl,
            title: item.title,
            author: item.author,
            coverUrl: item.coverUrl,
            bookHost: item.host,
            episodes: episodes,
            refreshesTOC: fromStore,
            recorder: recorder
        )
        let entries = source.entries(for: episodes)
        let startId = "#\(start.index)@\(start.url)"
        let seconds = resumeSeconds(book: book, launch: launch, episode: start)
        if let seconds { source.setResumeSeconds(Double(seconds), for: startId) }
        AppLogger.shared.log("🎬 [ShortDrama] Mở feed phim ngắn nhiều tập: \(entries.count) tập, bắt đầu tập \(start.index) (giây \(seconds ?? 0), mục lục \(fromStore ? "trên máy" : "màn xem phim vừa tải"))")
        return Prepared(source: source, entries: entries, startId: startId)
    }

    static func resumeSeconds(book: Book?, launch: BookContentLaunch, episode: VideoPlaybackSession.Episode) -> Int? {
        if let seconds = launch.initialParagraphIndex, seconds >= 0 {
            return seconds > 0 ? seconds : nil
        }
        guard let book, book.currentChapterIndex == episode.index,
              book.currentChapterPage > minimumResumeSeconds else { return nil }
        if launch.initialParagraphIndex == nil { return book.currentChapterPage }
        guard !episode.title.isEmpty, book.currentChapterTitle == episode.title else { return nil }
        return book.currentChapterPage
    }

    static func fetchBook(_ bookId: String, in context: ModelContext) -> Book? {
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate<Book> { $0.bookId == bookId })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    private static func nonEmpty(_ value: String?) -> String? {
        ExtensionHostResolver.nonEmpty(value)
    }
}
