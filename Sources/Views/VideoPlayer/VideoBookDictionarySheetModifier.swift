import SwiftUI

/// Màn **"Từ điển truyện"** của trình phát phim (ngăn kéo `⋯`, 1.3.840) — như Reader / truyện tranh: `BookDictionaryView`
/// theo `bookId` của phim đang phát (phim đang phát luôn có `Book`, kể cả ẩn — `ensureHistoryBook`). **Toàn màn** từ 1.3.1188
/// (trước là sheet kính), đóng bằng ⌄ của `DictionaryHubView`.
///
/// Sửa name / VP ⇒ `.translationDictionariesDidUpdate` ⇒ phụ đề cứng tự dịch lại (`VideoHardSubtitleEngine+Translation`).
/// Đóng màn ⇒ dịch lại phụ đề mềm đã nạp (`retranslateSubtitles`, không nạp lại phim). Trình bày bằng UIKit
/// (`VideoPlayerPresenter`) ⇒ tự gắn `.preferredColorScheme(.dark)` + `.appAccentTint()` như `MediaCaptionTranslationSheet`.
struct VideoBookDictionarySheetModifier: ViewModifier {
    @Binding var isPresented: Bool
    let session: VideoPlaybackSession

    func body(content: Content) -> some View {
        content.fullScreenCover(isPresented: $isPresented, onDismiss: { session.retranslateSubtitles() }) {
            if let launch = session.launch {
                NavigationStack {
                    BookDictionaryView(
                        bookId: launch.bookId,
                        bookName: launch.bookTitle ?? session.bookTitle,
                        isPresentedAsSheet: true
                    )
                }
                .opaqueScreenBackground()
                .preferredColorScheme(.dark)
                .appAccentTint()
            } else {
                // Toàn màn không vuốt đóng được: phim đã thôi phát ⇒ đóng ngay, khỏi kẹt màn trống.
                Color.clear.onAppear { isPresented = false }
            }
        }
    }
}
