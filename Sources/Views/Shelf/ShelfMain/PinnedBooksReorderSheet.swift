import SwiftUI

/// Sheet **sắp xếp lại** nhóm "Đang ghim" của Kệ sách — chép đúng khuôn `CollectionsReorderSheet` (`List` + `.onMove`,
/// luôn ở chế độ sửa, tiêu đề "Sắp xếp lại", nền kính do chỗ trình bày gắn).
///
/// Vì sao là sheet riêng: Kệ có ba kiểu hiển thị (danh sách / lưới / chỉ bìa) mà `LazyVGrid` không có `onMove` ⇒ một
/// màn kéo thả chung cho mọi kiểu, như tab Bộ sưu tập.
///
/// Không ghi SwiftData: thứ tự là danh sách `bookId` của `PinnedBookOrderStore`. `books` = các truyện ghim **đang hiện**
/// trên Kệ (đã qua lọc NSFW + lọc loại); truyện ghim đang ẩn giữ nguyên chỗ (`applyVisibleOrder`). Thân sheet tự xếp lại
/// `books` theo store (đọc `orderedIds` trong `body`) ⇒ kéo xong hàng đứng đúng chỗ mới ngay, không chờ Kệ dựng lại.
struct PinnedBooksReorderSheet: View {
    let books: [Book]

    var body: some View {
        let ordered = PinnedBookOrderStore.sorted(books, order: PinnedBookOrderStore.shared.orderedIds) { $0.bookId }
        NavigationStack {
            List { Group {
                Section {
                    ForEach(ordered) { book in
                        row(book)
                    }
                    .onMove { source, destination in
                        move(ordered, from: source, to: destination)
                    }
                } header: {
                    SectionHelpHeader("Đang ghim", paragraphs: [
                        "Kéo tay nắm bên phải để đổi thứ tự. Thứ tự này là thứ tự nhóm Đang ghim trên Kệ sách, ở mọi kiểu hiển thị.",
                        "Truyện vừa ghim đứng đầu nhóm. Đang lọc loại / NSFW thì chỉ xếp các truyện đang hiện, truyện ghim đang ẩn giữ nguyên chỗ."
                    ])
                }
            }.glassSheetRows() }
            // Luôn ở chế độ sửa: màn này chỉ có một việc, không cần bấm thêm nút Sửa.
            .environment(\.editMode, .constant(.active))
            .pageTitle("Sắp xếp lại")
            .presentationDragIndicator(.visible)
        }
    }

    private func row(_ book: Book) -> some View {
        // Tên theo cấu hình dịch như thẻ Kệ (`BookDisplayTranslation.title` đã viết hoa chữ đầu mỗi từ).
        let options = BookDisplayTranslation.listOptions(for: book)
        return HStack(spacing: 10) {
            BookCoverView(
                bookId: book.bookId,
                coverUrl: book.coverUrl,
                width: 28,
                height: 40,
                host: book.host,
                extensionPackageId: book.extensionPackageId
            )
            .cornerRadius(4)
            Text(BookDisplayTranslation.title(book.title, options))
                .font(.subheadline)
                .lineLimit(1)
            Spacer(minLength: 4)
        }
    }

    private func move(_ ordered: [Book], from source: IndexSet, to destination: Int) {
        let previous = ordered.map(\.bookId)
        var next = previous
        next.move(fromOffsets: source, toOffset: destination)
        PinnedBookOrderStore.shared.applyVisibleOrder(previousVisible: previous, newVisible: next)
    }
}

extension View {
    /// Trình bày `PinnedBooksReorderSheet` — tách khỏi `ShelfView.body` (đã rất dài) để body không phình thêm.
    func pinnedBooksReorderSheet(isPresented: Binding<Bool>, books: [Book]) -> some View {
        sheet(isPresented: isPresented) {
            Group {
                PinnedBooksReorderSheet(books: books)
            }
            .appGlassSheet()
        }
    }
}
