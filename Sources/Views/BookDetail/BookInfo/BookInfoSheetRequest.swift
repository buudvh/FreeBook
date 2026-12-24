import Foundation

/// Một lần mở popup "Chi tiết sách" (`.bookInfoSheet(item:)`).
struct BookInfoSheetRequest: Identifiable {
    /// Truyện đã lưu trên máy; `nil` = đang xem ở Chi tiết, chưa lưu ⇒ không sửa được, không có bản tải.
    let book: Book?
    let bookId: String
    let packageId: String
    let title: String
    let author: String
    let coverUrl: String
    let detailUrl: String
    let host: String?
    /// Chương đang mở ở màn đọc; `nil` ⇒ tiến độ đã lưu của `book`.
    var openChapterIndex: Int?
    /// Số chương màn gọi đang có — dùng khi mục lục chưa ghi xuống máy.
    var knownChapterCount = 0
    /// Màn gọi mới nạp một phần mục lục (nhiều trang) ⇒ số ghi kèm "+".
    var isChapterCountPartial = false

    var id: String { bookId }

    init(book: Book, openChapterIndex: Int? = nil, knownChapterCount: Int = 0) {
        self.book = book
        bookId = book.bookId
        packageId = book.extensionPackageId
        title = book.title
        author = book.author
        coverUrl = book.coverUrl
        detailUrl = book.detailUrl
        host = book.host
        self.openChapterIndex = openChapterIndex
        self.knownChapterCount = knownChapterCount
    }

    init(
        unsavedBookId: String, packageId: String, title: String, author: String, coverUrl: String, detailUrl: String,
        host: String?, knownChapterCount: Int, isChapterCountPartial: Bool
    ) {
        book = nil
        bookId = unsavedBookId
        self.packageId = packageId
        self.title = title
        self.author = author
        self.coverUrl = coverUrl
        self.detailUrl = detailUrl
        self.host = host
        self.knownChapterCount = knownChapterCount
        self.isChapterCountPartial = isChapterCountPartial
    }
}
