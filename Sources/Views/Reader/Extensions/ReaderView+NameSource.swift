import SwiftUI

/// Màn "Name từ tiện ích" mở từ hàng cùng tên ở ngăn kéo "…" của Reader (`ReaderHeaderFooterOverlayView`, ngay dưới "Lọc
/// name local", chỉ khi truyện đã có trong thư viện) — plan `2026-12-10-plan-name-extension.md`. Đặt ở file riêng để
/// `ReaderView.swift` chỉ có cờ `showingNameSource` và một lần gọi `withNameSourceScreen` trong `readerSheetLayer`.
///
/// Toàn màn như Lọc name local (`fullScreenCover`, ⌄ trong màn để đóng). Ô tìm điền sẵn **tên gốc** (`Book.title`), ô link
/// điền sẵn link chi tiết khi khớp `regexp` của tiện ích name đang chọn.
@MainActor
extension ReaderView {
    func withNameSourceScreen<Base: View>(_ base: Base) -> some View {
        // `onDismiss`: cú nhảy về chương TTS đang đọc hoãn lúc màn này đang che Reader (`handlePlayingChapterJumpRequest`).
        base.fullScreenCover(isPresented: $showingNameSource, onDismiss: runPendingPlayingChapterJump) {
            let book = localBook
            NameSourceScreen(
                bookId: bookId,
                bookTitle: book?.title ?? bookTitle ?? "",
                bookDetailUrl: book?.detailUrl ?? bookDetailUrl ?? ""
            )
        }
    }
}
