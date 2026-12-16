import Foundation
import SwiftData

/// Ghi phim ngắn nhiều tập đang xem trong feed dọc vào thư viện (plan `2026-12-16-reels-short-feed.md`, đợt P6) — cùng
/// đường với màn xem phim (`VideoPlaybackSession.ensureHistoryBook`) và `ForumNewsLibraryRecorder`:
/// - Chưa có `Book` ⇒ lượt ghi đầu tạo sách `isOnShelf=false` (`isHistory` theo `ExtensionHistoryPolicy`) kèm **đủ** mục
///   lục qua `ChapterContentRepository.saveChapterList(.replaceFullTOC)`; có `Book` mà máy chưa có mục lục ⇒ chỉ ghi mục
///   lục, không đè tên / bìa người dùng đã sửa.
/// - Tiến độ đi `ReadingProgressStore.checkpoint` theo nghĩa của phim: `currentChapterIndex` = chỉ số tập trong mục lục
///   đủ (kể cả dòng `section`), `currentChapterPage` = **số giây**. Nhịp 0,5 s của feed chỉ ghi khi đổi tập, khi bắt buộc
///   (rời trang, đóng feed, hết tập) hoặc mỗi `periodicInterval` — như trình phát phim.
/// - Lưu = lên Kệ: có `Book` ⇒ `BookTransactionCoordinator.setOnShelf`; chưa có ⇒ tạo sách `isOnShelf=true` bằng mục lục
///   đang có (không gọi nguồn).
///
/// Mọi lượt ghi chạy **tuần tự** trên một chuỗi `Task` (giữ `self` mạnh tới khi xong — feed đóng vẫn ghi nốt lượt cuối):
/// tạo sách, tiến độ và lưu kệ không chạy đua trên cùng `bookId`; `persist` ghi đúng snapshot được đưa nên hai lượt chạy
/// song song có thể để tập cũ thắng.
@MainActor
final class ShortDramaLibraryRecorder {
    struct Item: Sendable {
        let bookId: String
        let packageId: String
        let detailUrl: String
        let title: String
        let author: String
        let coverUrl: String
        let desc: String
        let sourceName: String
        let host: String?
    }

    /// Như nhịp "định kỳ" của `VideoPlaybackSession.handleTick`.
    static let periodicInterval: TimeInterval = 10

    let item: Item
    private let modelContainer: ModelContainer
    /// Mục lục đủ (kể cả `section`) — dùng khi tạo sách / ghi mục lục.
    private var chapters: [ChapterMetadataSnapshot]
    /// `Book` đã có **và** `ChapterStore` đã có mục lục của nó ⇒ chỉ còn ghi tiến độ.
    private var hasStoredTOC: Bool
    private var chain: Task<Void, Never>?
    private var lastWritten: (episode: Int, seconds: Int)?
    private var lastWriteUptime: TimeInterval = 0

    init(item: Item, modelContainer: ModelContainer, chapters: [ChapterMetadataSnapshot], hasStoredTOC: Bool) {
        self.item = item
        self.modelContainer = modelContainer
        self.chapters = chapters
        self.hasStoredTOC = hasStoredTOC
    }

    // MARK: - Tiến độ

    /// Ghi tập + giây. `force` = ghi ngay (rời trang, đóng feed, hết tập); còn lại chỉ ghi khi đổi tập hoặc đã quá
    /// `periodicInterval` từ lần ghi trước.
    func record(episodeIndex: Int, episodeTitle: String, seconds: Int, force: Bool) {
        let now = ProcessInfo.processInfo.systemUptime
        if let last = lastWritten, last.episode == episodeIndex {
            guard last.seconds != seconds else { return }
            guard force || now - lastWriteUptime >= Self.periodicInterval else { return }
        }
        lastWritten = (episode: episodeIndex, seconds: seconds)
        lastWriteUptime = now
        let snapshot = ReadingProgressSnapshot(
            bookId: item.bookId,
            chapterIndex: episodeIndex,
            paragraphIndex: seconds,
            chapterTitle: episodeTitle
        )
        enqueue {
            guard await self.ensureBook(episodeIndex: episodeIndex, isOnShelf: false) else { return }
            do {
                try await ReadingProgressStore.shared.checkpoint(snapshot)
            } catch {
                AppLogger.shared.log("❌ [ShortDrama] Lỗi lưu tiến độ xem: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Mục lục

    /// Mục lục vừa làm mới từ nguồn (thêm tập ở cuối). Đã có sách ⇒ ghi đè đủ; chưa có ⇒ lần tạo sách dùng bản mới.
    func adoptRefreshedTOC(_ refreshed: [ChapterMetadataSnapshot]) {
        chapters = refreshed
        guard hasStoredTOC else { return }
        enqueue {
            do {
                _ = try await ChapterContentRepository.shared.saveChapterList(
                    bookId: self.item.bookId,
                    createSnapshot: nil,
                    chapters: refreshed,
                    mode: .replaceFullTOC,
                    protectedTTSChapter: VideoWatchModel.activeTTSProtectedChapter
                )
                AppLogger.shared.log("🎬 [ShortDrama] Đã lưu mục lục làm mới (\(refreshed.count) tập)")
            } catch {
                if !(error is CancellationError) {
                    AppLogger.shared.log("❌ [ShortDrama] Không lưu được mục lục làm mới: \(error.localizedDescription)")
                }
            }
        }
    }

    // MARK: - Kệ

    /// Nút lưu / chạm đúp của feed. Toast thuộc View ⇒ trả `Outcome` (cùng kiểu với feed item).
    func saveToShelf(currentEpisodeIndex: Int) async -> VideoWatchShelfAdder.Outcome {
        let previous = chain
        let task = Task { () -> VideoWatchShelfAdder.Outcome in
            await previous?.value
            return await self.performSaveToShelf(currentEpisodeIndex: currentEpisodeIndex)
        }
        chain = Task { _ = await task.value }
        return await task.value
    }

    private func performSaveToShelf(currentEpisodeIndex: Int) async -> VideoWatchShelfAdder.Outcome {
        let context = modelContainer.mainContext
        guard let book = fetchBook() else {
            guard await ensureBook(episodeIndex: currentEpisodeIndex, isOnShelf: true) else {
                return .failed("Chưa lưu được phim này vào thư viện.")
            }
            AppLogger.shared.log("🎬 [ShortDrama] Thêm phim ngắn nhiều tập vào kệ (tạo sách mới)")
            return .added
        }
        if !hasStoredTOC {
            _ = await ensureBook(episodeIndex: currentEpisodeIndex, isOnShelf: true)
        }
        guard !book.isOnShelf else { return .alreadyOnShelf }
        if case .failure(let error) = BookTransactionCoordinator.shared.setOnShelf(bookId: item.bookId, isOnShelf: true, in: context) {
            AppLogger.shared.log("❌ [ShortDrama] Không thêm được phim vào kệ: \(error.localizedDescription)")
            return .failed(error.localizedDescription)
        }
        AppLogger.shared.log("🎬 [ShortDrama] Thêm phim ngắn nhiều tập vào kệ")
        return .added
    }

    // MARK: - Nội bộ

    private func enqueue(_ operation: @escaping @MainActor () async -> Void) {
        let previous = chain
        chain = Task {
            await previous?.value
            await operation()
        }
    }

    /// Bảo đảm có `Book` + mục lục trên máy. `false` ⇒ chưa có sách (thiếu tên / mục lục, ghi lỗi) — lượt sau thử lại.
    private func ensureBook(episodeIndex: Int, isOnShelf: Bool) async -> Bool {
        if hasStoredTOC { return true }
        let exists = fetchBook() != nil
        guard !chapters.isEmpty else { return exists }
        if !exists, item.title.isEmpty {
            AppLogger.shared.log("⚠️ [ShortDrama] Chưa có sách và thiếu tên phim ⇒ tiến độ chưa vào Lịch sử")
            return false
        }
        let createSnapshot = exists ? nil : makeCreateSnapshot(episodeIndex: episodeIndex, isOnShelf: isOnShelf)
        do {
            _ = try await ChapterContentRepository.shared.saveChapterList(
                bookId: item.bookId,
                createSnapshot: createSnapshot,
                chapters: chapters,
                mode: .replaceFullTOC,
                protectedTTSChapter: VideoWatchModel.activeTTSProtectedChapter
            )
            hasStoredTOC = true
            let note = createSnapshot == nil ? "" : ", tạo sách mới"
            AppLogger.shared.log("🎬 [ShortDrama] Đã lưu mục lục phim (\(chapters.count) tập\(note))")
            return true
        } catch {
            if !(error is CancellationError) {
                AppLogger.shared.log("❌ [ShortDrama] Không lưu được sách / mục lục của phim: \(error.localizedDescription)")
            }
            return exists
        }
    }

    private func makeCreateSnapshot(episodeIndex: Int, isOnShelf: Bool) -> TOCBookCreateSnapshot {
        let sourceUrl = ExtensionHostResolver.sourceUrl(packageId: item.packageId) ?? ""
        return TOCBookCreateSnapshot(
            bookId: item.bookId,
            title: item.title,
            author: item.author,
            coverUrl: item.coverUrl,
            desc: item.desc,
            detailUrl: item.detailUrl,
            sourceName: item.sourceName,
            sourceUrl: sourceUrl.isEmpty ? item.detailUrl : sourceUrl,
            extensionPackageId: item.packageId,
            currentChapterIndex: episodeIndex,
            currentChapterPage: 0,
            currentChapterTitle: chapters.first(where: { $0.index == episodeIndex })?.title ?? "",
            isOnShelf: isOnShelf,
            isHistory: ExtensionHistoryPolicy.recordsHistory(packageId: item.packageId),
            host: ExtensionHostResolver.nonEmpty(item.host)
        )
    }

    private func fetchBook() -> Book? {
        let targetBookId = item.bookId
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate<Book> { $0.bookId == targetBookId })
        descriptor.fetchLimit = 1
        return (try? modelContainer.mainContext.fetch(descriptor))?.first
    }
}
