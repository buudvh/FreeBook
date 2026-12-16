import SwiftUI

/// Trình bày màn "Chương đã tải" từ màn gọi sheet nhấn giữ (Kệ / Lịch sử, Bộ sưu tập, Tìm trên kệ) khi ô "Chương đã tải"
/// phát `.manageDownloadedChapters` — sheet nhấn giữ đã đóng xong (`BookActionSheet.emit`). Danh sách dài ⇒ nấc 0,88 như
/// mục lục, không đo chiều cao; nền kính.
struct DownloadedChaptersSheetModifier: ViewModifier {
    @Binding var book: Book?

    func body(content: Content) -> some View {
        content.sheet(item: $book) { book in
            DownloadedChaptersView(book: book)
                .presentationDetents([.fraction(0.88)])
                .presentationDragIndicator(.visible)
                .appGlassSheet()
        }
    }
}

extension View {
    func downloadedChaptersSheet(book: Binding<Book?>) -> some View {
        modifier(DownloadedChaptersSheetModifier(book: book))
    }
}
