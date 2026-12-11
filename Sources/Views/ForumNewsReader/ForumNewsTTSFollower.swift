import Combine
import Foundation

/// Màn đọc diễn đàn / tin tức **theo câu TTS đang đọc** (1.3.1291, anh Bửu chọn "Tô câu như Reader"; plan
/// `Docs/Plans/2026-12-11-plan-forum-news-tts.md`).
///
/// - Nghe `TTSManager.playbackSnapshot` (chỉ khi màn đang mở): TTS đang đọc đúng chủ đề / bài này ⇒ dòng đang đọc của
///   `ForumNewsTTSProvider` ⇒ khoá khối + dòng con ⇒ `RichTTSHighlightCenter` tô vùng câu (không vẽ lại SwiftUI).
/// - Bài / khối đang đọc đổi ⇒ `onReadingItemChanged(trang, chỉ số)` để màn cuộn tới; màn trả `false` khi chưa cuộn được
///   (trang chưa tải — màn nối trang) ⇒ thử lại ở câu sau.
/// - Người đọc tự kéo nội dung ⇒ `isFollowing = false` (thôi cuộn theo, vẫn tô) cho tới lần bấm Nghe / tai nghe sau — như
///   Reader tắt tự cuộn khi người đọc kéo trang lúc đang nghe.
@MainActor
final class ForumNewsTTSFollower {
    var isFollowing = true
    var onReadingItemChanged: ((_ page: Int, _ itemIndex: Int) -> Bool)?

    private var cancellable: AnyCancellable?
    private var bookId = ""
    private var followedItem: (page: Int, item: Int)?

    func start(bookId: String) {
        guard !bookId.isEmpty, self.bookId != bookId || cancellable == nil else { return }
        self.bookId = bookId
        cancellable = TTSManager.shared.$playbackSnapshot
            .receive(on: RunLoop.main)
            .sink { [weak self] snapshot in self?.refresh(snapshot) }
        refresh(TTSManager.shared.playbackSnapshot)
    }

    func stop() {
        cancellable?.cancel()
        cancellable = nil
        followedItem = nil
        RichTTSHighlightCenter.shared.setTarget(nil)
    }

    private func refresh(_ snapshot: TTSPlaybackSnapshot) {
        let lineId = snapshot.currentParentParagraphIndex
        guard snapshot.playingBookId == bookId,
              let provider = TTSExternalChapterSource.provider(for: bookId) as? ForumNewsTTSProvider,
              let script = provider.script(for: snapshot.playingChapterIndex),
              script.lines.indices.contains(lineId) else {
            RichTTSHighlightCenter.shared.setTarget(nil)
            return
        }
        let line = script.lines[lineId]
        RichTTSHighlightCenter.shared.setTarget(line.blockKey.map { key in
            RichTTSHighlightCenter.Target(
                blockKey: key,
                segment: line.segment,
                range: snapshot.highlightRange,
                spokenText: TTSManager.shared.spokenLineText(lineId: lineId)
            )
        })
        let page = snapshot.playingChapterIndex
        guard isFollowing, followedItem?.page != page || followedItem?.item != line.itemIndex else { return }
        if onReadingItemChanged?(page, line.itemIndex) == true {
            followedItem = (page, line.itemIndex)
        }
    }
}
