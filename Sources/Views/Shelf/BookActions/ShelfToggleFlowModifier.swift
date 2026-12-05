import SwiftUI
import SwiftData

/// Luồng của nút icon thêm/bỏ kệ trong danh sách chương Reader chữ và mục lục comic.
///
/// - Thêm: `BookActionRunner.addToShelf` (tự toast) rồi mở `CollectionPickerSheet` — giống màn Chi tiết.
/// - Bỏ: **bỏ ngay, không hỏi** (1.3.738) — `BookActionRunner.removeFromShelfOnly` (tự toast): truyện rời kệ, rời mọi bộ
///   sưu tập và bỏ ghim, nhưng giữ file/tiến độ và về Lịch sử. **Không** dùng `BookDetailView.removeFromShelf`: đường đó
///   xoá hẳn truyện (`BookStorageManager.deleteBookAsync`), trong khi truyện đang mở ngay trong Reader.
/// - Sheet chọn bộ sưu tập gắn ở gốc view của nơi dùng, không gắn trong `ToolbarItem`.
/// - Icon dùng chung với công tắc kệ ở `BookActionSheet`: `glyph(isOnShelf:)` — sách + / sách ✓ (xanh lá).
struct ShelfToggleFlowModifier: ViewModifier {
    @Binding var collectionPickerBook: Book?
    /// Sheet đo trước (1.3.1196) không thừa hưởng environment ⇒ truyền context cho `@Query` của sheet.
    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content
            .glassPremeasuredSheet(item: $collectionPickerBook, key: "Chọn bộ sưu tập") { book in
                CollectionPickerSheet(bookId: book.bookId)
                    .modelContext(modelContext)
            }
    }

    /// Icon nút kệ (1.3.1230): sách + khi chưa ở kệ, sách ✓ khi đã ở kệ (chạm để bỏ) — chỗ đang ở kệ tô xanh lá.
    /// Trước là `bookmark.fill` / `bookmark.slash.fill` đỏ — mục lục Reader còn dùng `bookmark.fill` cho dấu trang nên hai
    /// nghĩa trùng icon.
    static func glyph(isOnShelf: Bool) -> AppGlyph {
        isOnShelf ? .bookCheck : .bookPlus
    }

    static func accessibilityLabel(isOnShelf: Bool) -> String {
        isOnShelf ? "Xoá khỏi kệ sách" : "Thêm vào kệ sách"
    }

    /// Bấm nút: chưa ở kệ ⇒ thêm rồi mời chọn bộ sưu tập; đã ở kệ ⇒ bỏ khỏi kệ ngay.
    @MainActor
    static func toggle(
        _ book: Book,
        in context: ModelContext,
        collectionPickerBook: Binding<Book?>
    ) {
        if book.isOnShelf {
            BookActionRunner.removeFromShelfOnly(book, in: context)
            return
        }
        BookActionRunner.addToShelf(book, in: context)
        // `addToShelf` tự toast khi lỗi; chỉ mời chọn bộ sưu tập khi cờ đã thật sự bật.
        if book.isOnShelf {
            collectionPickerBook.wrappedValue = book
        }
    }
}

extension View {
    func shelfToggleFlow(collectionPickerBook: Binding<Book?>) -> some View {
        modifier(ShelfToggleFlowModifier(collectionPickerBook: collectionPickerBook))
    }
}
