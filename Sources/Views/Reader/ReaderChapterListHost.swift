import SwiftUI

/// Lớp vỏ **không có trạng thái** của `ReaderChapterListView`, chỉ để mang phép so `==` cho `.equatable()`.
///
/// Danh sách chương là nội dung của sheet gốc (`ReaderView.readerChapterListSheet`): sheet còn mở thì mỗi pass body
/// của `ReaderView` (publish VM, lưu tiến độ) lại dựng closure nội dung sheet, nên nếu không chặn thì header + `List`
/// đều tính lại. (Trước 1.3.604 danh sách là overlay giữ mounted suốt phiên, ẩn bằng opacity/offset.)
///
/// **Lỗi thật 1.3.510** — vì sao `==` phải nằm ở vỏ, không đặt trên chính `ReaderChapterListView`: commit
/// `c9e7c20a` cho view thật (có `@State searchQuery` và đọc store `@Observable`) conform `Equatable` rồi bọc
/// `.equatable()`. Kết quả trên máy: gõ ô "Tìm kiếm chương..." danh sách không đổi, dù truy vấn đã trả đúng kết
/// quả vào store; phải đóng rồi mở lại danh sách (input `isPresented` đổi làm `==` khác) thì kết quả mới hiện.
/// Các `@State` nội bộ khác (đảo thứ tự, đang cập nhật mục lục, đang tải chương lẻ) kẹt cùng kiểu. Khuôn đúng:
/// `==` đặt ở vỏ này (không `@State`, không đọc store); view thật bên trong **không** `Equatable` nên `@State`
/// và Observation cập nhật bình thường, còn nhịp vẽ lại của `ReaderView` vẫn bị chặn ở đây.
///
/// `==` so **mọi** input giá trị; class (`@Model`, store `@Observable`) so theo identity. Closure bị bỏ qua, cùng
/// hợp đồng với `ParagraphCardView`. Thêm stored property mới thì phải thêm vào `==`.
struct ReaderChapterListHost: View, Equatable {
    let bookId: String
    let bookTitle: String?
    let bookAuthor: String?
    let bookCoverUrl: String?
    let bookDetailUrl: String?
    let localBook: Book?
    let ext: Extension?
    let currentChapterIndex: Int
    /// Tên chương đang đọc (đã dịch, như đầu trang Reader) — chữ của viên "về chương đang đọc".
    let currentChapterTitle: String
    let isPresented: Bool
    let isTranslationEnabled: Bool
    let shouldConvertTraditionalToSimplified: Bool
    let theme: ReaderTheme
    let store: ReaderChapterListStore
    /// Tên chương / tên truyện bằng tiện ích dịch (store của `ReaderView`, so theo identity).
    let titleTranslations: ReaderTitleTranslationStore
    @Binding var onlineChapters: [ChapterResult]
    let isLocalTXTBook: Bool
    /// Tab mở sẵn (Mục lục / Dấu trang / Ghi chú, 1.3.1040) + mở chỗ đã lưu (chương, link chương, id đoạn — -1 = đầu chương).
    var initialTab: ReaderChapterListTab = .chapters
    var onOpenAnnotation: ((Int, String, Int) -> Void)? = nil
    let onSelectChapter: (Int) -> Void
    let onClose: () -> Void
    let onLocalTOCRefreshed: ((LocalTOCRefreshResult) -> Void)?
    var onOpenBookDetail: (() -> Void)? = nil
    /// Trình duyệt "Mở link lỗi" của lượt cập nhật mục lục lỗi mở / đóng (closure — không vào `==`).
    var onErrorLinkBrowserChange: ((Bool) -> Void)? = nil

    var body: some View {
        ReaderChapterListView(
            bookId: bookId,
            bookTitle: bookTitle,
            bookAuthor: bookAuthor,
            bookCoverUrl: bookCoverUrl,
            bookDetailUrl: bookDetailUrl,
            localBook: localBook,
            ext: ext,
            currentChapterIndex: currentChapterIndex,
            currentChapterTitle: currentChapterTitle,
            isPresented: isPresented,
            isTranslationEnabled: isTranslationEnabled,
            shouldConvertTraditionalToSimplified: shouldConvertTraditionalToSimplified,
            theme: theme,
            store: store,
            titleTranslations: titleTranslations,
            onlineChapters: $onlineChapters,
            isLocalTXTBook: isLocalTXTBook,
            initialTab: initialTab,
            onOpenAnnotation: onOpenAnnotation,
            onSelectChapter: onSelectChapter,
            onClose: onClose,
            onLocalTOCRefreshed: onLocalTOCRefreshed,
            onOpenBookDetail: onOpenBookDetail,
            onErrorLinkBrowserChange: onErrorLinkBrowserChange
        )
    }

    static func == (lhs: ReaderChapterListHost, rhs: ReaderChapterListHost) -> Bool {
        return lhs.bookId == rhs.bookId &&
               lhs.bookTitle == rhs.bookTitle &&
               lhs.bookAuthor == rhs.bookAuthor &&
               lhs.bookCoverUrl == rhs.bookCoverUrl &&
               lhs.bookDetailUrl == rhs.bookDetailUrl &&
               lhs.localBook === rhs.localBook &&
               lhs.ext == rhs.ext &&
               lhs.currentChapterIndex == rhs.currentChapterIndex &&
               lhs.currentChapterTitle == rhs.currentChapterTitle &&
               lhs.isPresented == rhs.isPresented &&
               lhs.isTranslationEnabled == rhs.isTranslationEnabled &&
               lhs.shouldConvertTraditionalToSimplified == rhs.shouldConvertTraditionalToSimplified &&
               lhs.theme == rhs.theme &&
               lhs.store === rhs.store &&
               lhs.titleTranslations === rhs.titleTranslations &&
               lhs.onlineChapters == rhs.onlineChapters &&
               lhs.isLocalTXTBook == rhs.isLocalTXTBook &&
               lhs.initialTab == rhs.initialTab
    }
}
