import Foundation
import Observation

/// Trạng thái màn đọc **bài báo** (plan `2026-12-10-plan-forum-news-extension.md` đợt D, mockup F5): chạy `article.js`
/// (`ExtensionManager.newsArticle`), tách nội dung thành khối ngoài main, ghi Lịch sử (tên / bìa / tác giả: của bài, thiếu
/// thì của item — hợp đồng vbook) và tiến độ (`currentChapterPage` = chỉ số khối đầu màn hình).
@MainActor
@Observable
final class NewsArticleSession {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String, link: SourceErrorLink?)
    }

    let request: ForumNewsReaderRequest
    let bookId: String
    private(set) var phase: Phase = .loading
    private(set) var article: NewsArticle?
    private(set) var blocks: [RichBlock] = []
    /// Khối cần cuộn tới sau khi tải xong (mở lại từ Kệ).
    private(set) var scrollTarget: Int?

    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var progressTask: Task<Void, Never>?
    /// Đã có `Book` cho chủ đề / bài báo này — màn đọc theo dõi để bật nút kệ ngay khi sách vừa được tạo (sách tạo **sau** khi
    /// trang hiện, `recordOpen`); chưa có ⇒ không ghi tiến độ.
    private(set) var bookExists: Bool
    @ObservationIgnored private(set) var currentBlockIndex = 0

    static let pageTitle = "Bài báo"

    init(request: ForumNewsReaderRequest, bookId: String, bookExists: Bool) {
        self.request = request
        self.bookId = bookId
        self.bookExists = bookExists
    }

    func start() {
        loadTask?.cancel()
        phase = .loading
        loadTask = Task { [weak self] in await self?.load() }
    }

    func consumeScrollTarget() { scrollTarget = nil }

    /// Cuộn theo khối TTS đang đọc (`ForumNewsTTSFollower`).
    func follow(block: Int) { scrollTarget = block }

    private func load() async {
        guard let ext = ExtensionLibraryRepository.snapshot(packageId: request.packageId), !ext.localPath.isEmpty else {
            phase = .failed(message: "Tiện ích nguồn chưa được cài hoặc đã bị gỡ.", link: nil)
            return
        }
        do {
            let loaded = try await ExtensionManager.shared.newsArticle(
                localPath: ext.localPath, downloadUrl: ext.downloadUrl, configJson: ext.configJson, url: request.detailUrl
            )
            try Task.checkCancellation()
            let baseURL = request.detailUrl
            let parsed = await Task.detached(priority: .userInitiated) {
                loaded.contentIsMarkdown
                    ? RichMarkdownParser.parse(loaded.content, baseURL: baseURL)
                    : RichContentParser.parse(html: loaded.content, baseURL: baseURL)
            }.value
            guard !Task.isCancelled else { return }
            article = loaded
            blocks = parsed
            phase = .loaded
            if let start = request.startPostIndex, start > 0, start < parsed.count { scrollTarget = start }
            await recordOpen(loaded)
        } catch is CancellationError {
            return
        } catch {
            let link = SourceErrorLink.resolve(from: error, fallback: request.detailUrl, host: request.host)
            phase = .failed(message: error.localizedDescription, link: link)
        }
    }

    // MARK: - Thư viện / tiến độ

    private func recordOpen(_ loaded: NewsArticle) async {
        if !bookExists {
            var item = libraryItem
            item = ForumNewsLibraryRecorder.Item(
                bookId: item.bookId, kind: .news, packageId: item.packageId, detailUrl: item.detailUrl,
                title: Self.firstNonEmpty(request.title, loaded.name), author: Self.firstNonEmpty(request.author, loaded.author),
                coverUrl: Self.firstNonEmpty(request.coverUrl, loaded.cover), sourceName: item.sourceName, host: item.host
            )
            bookExists = await ForumNewsLibraryRecorder.ensureBook(item, bookExists: false, pageTitle: Self.pageTitle)
        } else {
            ForumNewsBookKindStore.shared.record(.news, bookId: bookId, packageId: request.packageId)
        }
        ForumNewsReadMarks.shared.markRead(packageId: request.packageId, link: request.detailUrl)
        scheduleProgressSave(immediately: true)
    }

    /// Khối đầu màn hình đổi ⇒ ghi tiến độ sau 3 giây.
    func noteVisibleBlock(_ index: Int?) {
        guard let index, index != currentBlockIndex else { return }
        currentBlockIndex = index
        scheduleProgressSave(immediately: false)
    }

    func flushProgress() {
        guard phase == .loaded else { return }
        scheduleProgressSave(immediately: true)
    }

    private func scheduleProgressSave(immediately: Bool) {
        progressTask?.cancel()
        // Chưa có `Book` (thiếu tên / tạo lỗi) ⇒ không có chỗ ghi tiến độ.
        guard bookExists else { return }
        let bookId = bookId, index = currentBlockIndex
        progressTask = Task {
            if !immediately {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard !Task.isCancelled else { return }
            }
            await ForumNewsLibraryRecorder.checkpoint(bookId: bookId, pageIndex: 0, itemIndex: index, title: Self.pageTitle)
        }
    }

    var libraryItem: ForumNewsLibraryRecorder.Item {
        ForumNewsLibraryRecorder.Item(
            bookId: bookId, kind: .news, packageId: request.packageId, detailUrl: request.detailUrl,
            title: request.title ?? "", author: request.author ?? "", coverUrl: request.coverUrl ?? "",
            sourceName: request.sourceName, host: request.host
        )
    }

    /// Giá trị của item nếu có, không thì của bài.
    private static func firstNonEmpty(_ primary: String?, _ fallback: String) -> String {
        if let primary, !primary.trimmingCharacters(in: .whitespaces).isEmpty { return primary }
        return fallback
    }
}
