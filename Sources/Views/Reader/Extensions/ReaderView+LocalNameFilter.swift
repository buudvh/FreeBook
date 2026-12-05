import SwiftUI

/// Màn "Lọc name local" mở từ hàng cùng tên ở ngăn kéo "…" của Reader (`ReaderHeaderFooterOverlayView`, ngay dưới
/// "Từ điển truyện", chỉ khi truyện đã có trong thư viện). Đặt ở file riêng để `ReaderView.swift` không phình thêm:
/// ở đó chỉ có cờ `showingLocalNameFilter` và một lần gọi `withLocalNameFilterSheet` trong `readerSheetLayer`.
///
/// Từ 1.3.1166 trình bày **toàn màn hình** (`fullScreenCover`, anh Bửu: "full màn hình luôn, kiểu như AI") thay cho sheet
/// kính — đóng bằng ⌄ trong màn (`LocalNameFilterSheet`), nền là nền trang thường. Nhận đúng cấu hình đọc của Reader như
/// màn AI (`aiFullScreenDestination`): chương đang hiện, bật dịch ⇒ tên chương ở phạm vi lọc là bản dịch, cờ phồn → giản
/// ⇒ chữ đưa vào bộ lọc là chữ Reader đang hiện.
@MainActor
extension ReaderView {
    func withLocalNameFilterSheet<Base: View>(_ base: Base) -> some View {
        // `onDismiss`: cú nhảy về chương TTS đang đọc hoãn lúc màn này đang che Reader (`handlePlayingChapterJumpRequest`).
        base.fullScreenCover(isPresented: $showingLocalNameFilter, onDismiss: runPendingPlayingChapterJump) {
            LocalNameFilterSheet(
                bookId: bookId,
                chapterIndex: readerPresentedChapterIndex,
                translatesChapterTitles: isTranslationEnabled,
                convertsTraditionalToSimplified: shouldConvertTraditionalToSimplified
            )
        }
    }
}
