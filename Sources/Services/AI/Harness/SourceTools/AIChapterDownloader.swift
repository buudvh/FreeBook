import Foundation

/// Tải chương của truyện đang đọc cho AI, đi đúng đường của nút tải trong mục lục (`ChapterContentRepository.load`), nên
/// chương nằm chung kho với chương người đọc tự tải.
enum AIChapterDownloader {
    /// Nhiều hơn chừng này thì giao cho hàng đợi tải của app.
    static let immediateLimit = 20
    /// Nguồn hỏng: dừng sau chừng này chương lỗi liên tiếp, không thử hết cả dãy.
    private static let maxConsecutiveFailures = 2

    /// Các chương chưa tải trong khoảng (chỉ số từ 0).
    static func missingChapters(bookId: String, first: Int, last: Int) async throws -> [StoredChapterSnapshot] {
        try await ChapterStore.shared.fetchOrderedTOC(bookId: bookId).filter {
            $0.index >= first && $0.index <= last && !$0.isSection && !$0.isCached && !$0.url.isEmpty
        }
    }

    /// Tải các chương còn thiếu; trả câu tóm tắt kết quả. Không tải được chương nào thì ném lỗi.
    static func download(
        bookId: String, first: Int, last: Int, progress: @Sendable (String) -> Void
    ) async throws -> String {
        let source = try AICurrentBookSource.load(bookId: bookId)
        let missing = try await missingChapters(bookId: bookId, first: first, last: last)
        guard let start = missing.first?.index, let end = missing.last?.index else {
            return "Các chương này đã có trên máy."
        }
        guard missing.count <= immediateLimit else {
            try await enqueue(bookId: bookId, first: start, last: end)
            return "Đã đưa \(missing.count) chương vào hàng đợi tải của app."
        }

        var done = 0
        var failed: [Int] = []
        var consecutiveFailures = 0
        var lastError = ""
        for chapter in missing {
            try Task.checkCancellation()
            guard consecutiveFailures < maxConsecutiveFailures else { break }
            progress("đang tải chương \(chapter.index + 1), xong \(done)/\(missing.count)")
            do {
                _ = try await fetch(chapter, of: source)
                done += 1
                consecutiveFailures = 0
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                failed.append(chapter.index + 1)
                consecutiveFailures += 1
                lastError = error.localizedDescription
            }
        }
        _ = await ChapterContentRepository.shared.flush(bookId: bookId)
        guard done > 0 else { throw AISourceError("Không tải được chương nào: \(lastError)") }
        guard done < missing.count else { return "Đã tải \(done) chương." }
        let failedList = failed.map(String.init).joined(separator: ", ")
        return "Đã tải \(done)/\(missing.count) chương. Lỗi ở chương \(failedList): \(lastError)"
    }

    /// Tải một chương và trả chữ gốc của nó. Việc ghi xuống máy chạy nền.
    static func fetch(_ chapter: StoredChapterSnapshot, of source: AICurrentBookSource) async throws -> String {
        guard let container = DownloadManager.shared.container else { throw AISourceError("App chưa sẵn sàng, thử lại sau.") }
        await ChapterContentRepository.shared.configure(container: container)
        let result = try await ChapterContentRepository.shared.load(ChapterContentRequest(
            bookId: source.bookId,
            chapterIndex: chapter.index,
            title: chapter.title,
            url: chapter.url,
            host: ExtensionHostResolver.chapterHost(
                chapterHost: chapter.host, bookHost: source.host, packageId: source.ext.packageId
            ),
            bookMetadata: nil,
            extensionInfo: TTSExtensionInfo(
                packageId: source.ext.packageId, localPath: source.ext.localPath,
                downloadUrl: source.ext.downloadUrl, configJson: source.ext.configJson
            ),
            forceRefresh: false
        ))
        return result.document.text.content
    }

    @MainActor
    private static func enqueue(bookId: String, first: Int, last: Int) throws {
        guard let container = DownloadManager.shared.container,
              let book = try AIBookFetcher.book(bookId, in: container.mainContext) else {
            throw AISourceError("Không thấy truyện trong máy.")
        }
        let taskId = UUID()
        // Ghi chương bắt đầu trước: tác vụ có thể chạy ngay khi vào hàng đợi.
        DownloadStartChapterStore.setStartChapter(first, taskId: taskId)
        DownloadManager.shared.enqueueTask(
            book: book,
            taskType: .download,
            startFromCurrent: false,
            limit: ChapterLimitOption(rawValue: last - first + 1),
            translate: false,
            container: container,
            taskId: taskId
        )
    }
}
