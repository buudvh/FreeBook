import SwiftUI

/// Mở rộng `ReaderView` tích hợp màn hình toàn màn hình AI Agent Harness.
extension ReaderView {
    @ViewBuilder
    internal var aiFullScreenDestination: some View {
        ReaderAIFullScreenView(
            bookId: bookId,
            bookTitle: readerBookDisplayTitle,
            chapterIndex: readerPresentedChapterIndex,
            chapterTitle: readerChapterDisplayTitle,
            currentChapterRawContent: currentChapterRawContentForAI,
            translatesChapterTitles: isTranslationEnabled,
            convertsTraditionalToSimplified: shouldConvertTraditionalToSimplified,
            onOpenChapter: { index in
                pendingAIChapterJump = index
                showingAIFullScreen = false
            }
        )
    }

    /// Chương chọn ở link của màn AI: nhảy khi màn đó đã đóng hẳn (Reader bị che thì cú nhảy có thể bị bỏ lượt).
    internal func runPendingAIChapterJump() {
        guard let index = pendingAIChapterJump else { return }
        pendingAIChapterJump = nil
        openAnnotationLocation(chapterIndex: index, chapterUrl: "", paragraphIndex: -1)
    }

    /// Mở màn hình AI Agent thông qua trạng thái fullScreenCover native của ReaderView.
    internal func openAIFromReader() {
        let context = AIRuntimeCoordinator.ActiveContext(
            bookId: bookId,
            bookTitle: readerBookDisplayTitle,
            chapterIndex: readerPresentedChapterIndex,
            chapterTitle: readerChapterDisplayTitle,
            currentChapterRawContent: currentChapterRawContentForAI,
            translatesChapterTitles: isTranslationEnabled,
            convertsTraditionalToSimplified: shouldConvertTraditionalToSimplified
        )
        AIRuntimeCoordinator.shared.updateContext(context)
        showingAIFullScreen = true
    }

    /// Lấy toàn bộ nội dung raw (chưa dịch) của chương đang hiển thị.
    internal var currentChapterRawContentForAI: String {
        guard let cached = viewModel?.cache.get(readerPresentedChapterIndex) else {
            return ""
        }
        let contentItems = cached.paragraphItems.filter { !$0.isTitle }
        if !contentItems.isEmpty {
            return contentItems.map { $0.original }.joined(separator: "\n")
        }
        return cached.originalContent
    }
}
