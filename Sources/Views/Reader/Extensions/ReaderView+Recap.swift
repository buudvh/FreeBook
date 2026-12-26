import SwiftUI

/// "Trước đó có gì?" trong Reader: thẻ gợi ý khi mở lại truyện bỏ lâu và mục trong menu `…`.
extension ReaderView {
    @ViewBuilder
    internal var recapPromptCard: some View {
        if let days = recapDaysAway, readerPresentedChapterIndex > 0 {
            BookRecapPromptCard(daysAway: days, onOpen: openRecap) {
                withAnimation(.easeInOut(duration: 0.2)) { recapDaysAway = nil }
            }
            .padding(.bottom, 64) // trên thanh Chương trước / sau
        }
    }

    internal func openRecap() {
        recapDaysAway = nil
        let index = readerPresentedChapterIndex
        guard index > 0 else {
            ToastManager.shared.show(message: "Đang ở chương đầu, chưa có gì để tóm tắt", type: .info)
            return
        }
        BookRecapPresenter.present(
            BookRecapRequest(
                bookId: bookId, packageId: localBook?.extensionPackageId ?? extensionPackageId,
                chapterIndex: index, chapterTitle: readerChapterDisplayTitle
            ),
            onOpenChapter: { openAnnotationLocation(chapterIndex: $0, chapterUrl: "", paragraphIndex: -1) }
        )
    }
}
