import SwiftUI

/// **Nghe** ở màn đọc diễn đàn / tin tức (1.3.1291, plan `Docs/Plans/2026-12-11-plan-forum-news-tts.md`): ô Nghe của bong
/// bóng bôi đen (đọc từ dòng chứa chỗ bôi đen) + nút tai nghe nổi góc dưới phải như Reader (đọc từ bài / khối đầu màn
/// hình; đang phát chủ đề / bài này ⇒ tạm dừng / phát tiếp).
///
/// Mỗi lần bắt đầu dựng một `ForumNewsTTSProvider` mới (trang màn đã tải ⇒ chữ dựng sẵn), đăng ký với
/// `TTSExternalChapterSource` rồi gọi `TTSManager.startSpeaking` như Reader — chương = trang (diễn đàn) / bài (tin tức), tự
/// sang trang sau qua nguồn. Không đọc tên chương ("Trang 3"): khoá `showChapterTitle_<bookId>` = `false` (màn này không có
/// công tắc tên chương — `ReaderSettingsView(showsChapterTitleOptions: false)`).
extension ForumNewsReaderScreen {
    /// Nút tai nghe tròn 52pt nền kính — cùng kiểu `ReaderView.readerEdgeButton`.
    @ViewBuilder
    var listenButton: some View {
        if thread?.phase == .loaded || news?.phase == .loaded {
            Button(action: toggleListening) {
                Image(systemName: "headphones")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(theme.textColor.opacity(0.9))
                    .floatingIconTransparency()
                    .frame(width: 52, height: 52)
                    .background { FloatingGlassBackground(isDark: theme == .dark, outline: theme.textColor.opacity(0.9)) }
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Đọc thành tiếng")
            .mediaDiscAnchor(.button)
            .padding(.trailing, 12)
            .padding(.bottom, 16)
        }
    }

    // MARK: - Theo câu đang đọc

    /// Tô câu + cuộn theo TTS (`ForumNewsTTSFollower`) — gọi khi màn hiện / có `bookId`.
    func startFollowingTTS() {
        guard !bookId.isEmpty else { return }
        applyTTSHighlightStyle()
        ttsFollower.onReadingItemChanged = { page, itemIndex in followReading(page: page, itemIndex: itemIndex) }
        ttsFollower.start(bookId: bookId)
    }

    /// Màu vệt câu theo nền đọc — như vệt TTS của Reader (`ReaderTheme.highlightUIColor`).
    func applyTTSHighlightStyle() {
        RichTTSHighlightCenter.shared.setStyle(.init(color: theme.highlightUIColor, textColor: theme.highlightTextUIColor))
    }

    /// Cuộn tới bài / khối TTS đang đọc; trang chưa tải ⇒ nối trang, báo chưa cuộn được (thử lại ở câu sau).
    private func followReading(page: Int, itemIndex: Int) -> Bool {
        AppLogger.shared.log("🎧 [ForumTTS] Theo câu đang đọc ⇒ cuộn tới trang \(page + 1), mục \(itemIndex)")
        if let thread {
            if let item = thread.visibleItems.first(where: { $0.pageIndex == page && $0.indexInPage == itemIndex }) {
                thread.follow(itemId: item.id)
                return true
            }
            // TTS đã sang trang chưa tải ⇒ nối trang kể cả khi đang tạm dừng quét (chỉ xem chủ thớt).
            if page > thread.lastLoadedPage { thread.loadNext(userInitiated: true) }
            return false
        }
        if let news {
            news.follow(block: itemIndex)
            return true
        }
        return false
    }

    /// Ô Nghe của bong bóng: đọc từ dòng chứa chỗ bôi đen.
    func listenFromSelection(_ selection: TextSelection) {
        guard let key = selection.blockKey else {
            ToastManager.shared.show(message: "Đoạn này chưa đọc được", recordsInInbox: false)
            return
        }
        let before = (selection.shown as NSString).substring(to: min(selection.range.location, (selection.shown as NSString).length))
        let segment = before.components(separatedBy: "\n").count - 1
        if let thread {
            guard let item = thread.items.first(where: { key.hasPrefix($0.id + "#") }) else { return }
            startListening(page: item.pageIndex) { $0.line(blockKey: key, segment: segment) }
        } else if news != nil {
            startListening(page: 0) { $0.line(blockKey: key, segment: segment) }
        }
    }

    /// Nút tai nghe: đang phát / tạm dừng chủ đề này ⇒ dừng / phát tiếp; không ⇒ đọc từ bài / khối đầu màn hình.
    private func toggleListening() {
        let tts = TTSManager.shared
        let playback = tts.playbackSnapshot
        if !bookId.isEmpty, playback.playingBookId == bookId {
            if playback.isPlaying {
                tts.pause()
            } else {
                ttsFollower.isFollowing = true
                tts.resume()
            }
            return
        }
        if let thread {
            let itemIndex = thread.currentItemIndex
            startListening(page: thread.pageIndex) { $0.firstLine(atOrAfterItem: itemIndex) }
        } else if let news {
            let blockIndex = news.currentBlockIndex
            startListening(page: 0) { $0.firstLine(atOrAfterItem: blockIndex) }
        }
    }

    // MARK: - Bắt đầu

    private func startListening(page: Int, line: (ForumNewsTTSScript) -> Int?) {
        guard !bookId.isEmpty, let provider = makeTTSProvider() else { return }
        guard let script = provider.script(for: page), !script.lines.isEmpty, let start = line(script) else {
            ToastManager.shared.show(message: "Không có chữ để đọc ở đây", recordsInInbox: false)
            return
        }
        TTSExternalChapterSource.register(provider, bookId: bookId)
        ttsFollower.isFollowing = true
        UserDefaults.standard.set(false, forKey: "showChapterTitle_\(bookId)")
        UserDefaults.standard.set(false, forKey: "removeDuplicatedTitle_\(bookId)")
        AppLogger.shared.log("🎧 [ForumTTS] Nghe \(request.kind == .news ? "bài báo" : "trang \(page + 1)") từ dòng \(start)/\(script.lines.count)")
        TTSManager.shared.startSpeaking(
            bookId: bookId,
            chapters: provider.chapters(including: page),
            currentIndex: page,
            chapterContent: script.content,
            startParagraphIndex: start,
            bookTitle: ttsBookTitle,
            coverUrl: request.coverUrl ?? "",
            bookDetailUrl: request.detailUrl,
            bookSourceName: request.sourceName,
            extensionInfo: nil,
            translationPackageId: request.packageId,
            author: request.author ?? "",
            // Cùng cờ dịch màn đang hiện (có gợi ý "nguồn tiếng Trung") — TTS tự tra thì thiếu gợi ý đó.
            translationEnabled: translator?.contentOptions.translates
        )
    }

    /// Nguồn chữ cho TTS, dựng sẵn chữ mọi trang màn đã tải (diễn đàn) / cả bài (tin tức).
    private func makeTTSProvider() -> ForumNewsTTSProvider? {
        if let thread {
            // Đang "Chỉ xem chủ thớt" ⇒ chỉ nghe chủ thớt (đổi công tắc lúc đang nghe áp từ lần bấm Nghe sau).
            let onlyOP = thread.showsOnlyOP
            let provider = ForumNewsTTSProvider(kind: .forum, bookId: bookId, request: request, onlyOP: onlyOP)
            let byPage = Dictionary(grouping: thread.items, by: \.pageIndex)
            for (page, items) in byPage {
                let sorted = items.sorted { $0.indexInPage < $1.indexInPage }
                provider.seed(page: page, script: ForumNewsTTSProvider.forumScript(sorted, page: page, onlyOP: onlyOP))
            }
            return provider
        }
        if let news, news.phase == .loaded {
            let title = news.article?.name.isEmpty == false ? (news.article?.name ?? "") : (request.title ?? "")
            let provider = ForumNewsTTSProvider(kind: .news(title: title), bookId: bookId, request: request)
            provider.seed(page: 0, script: .news(news.blocks))
            return provider
        }
        return nil
    }

    /// Tên hiện ở đĩa nghe / màn khoá: tên chủ đề (bỏ thẻ) hoặc tên bài báo — chữ gốc như Reader truyền `Book.title`.
    private var ttsBookTitle: String {
        if request.kind == .news, let name = news?.article?.name, !name.isEmpty { return name }
        let title = ThreadTitleTagParser.plainTitle(request.title ?? "")
        return title.isEmpty ? request.sourceName : title
    }
}
