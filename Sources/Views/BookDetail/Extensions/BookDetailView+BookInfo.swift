import SwiftUI

/// Popup "Chi tiết sách" (1.3.1422) mở từ ngăn kéo `…` của màn Chi tiết.
extension BookDetailView {
    /// Truyện đã lưu ⇒ sửa được, số liệu theo mục lục trên máy; chưa lưu ⇒ chỉ xem, số chương lấy từ mục lục vừa tải.
    func openBookInfo() {
        let onlineCount = onlineChapters.reduce(0) { $1.isSection ? $0 : $0 + 1 }
        if let book = localBook {
            bookInfoRequest = BookInfoSheetRequest(book: book, knownChapterCount: onlineCount)
            return
        }
        bookInfoRequest = BookInfoSheetRequest(
            unsavedBookId: actualBookId,
            packageId: extensionPackageId,
            title: title,
            author: author,
            coverUrl: coverUrl,
            detailUrl: initialDetailUrl,
            host: resolvedHost,
            knownChapterCount: onlineCount,
            isChapterCountPartial: tocPages.count > 1 && !remainingPagesLoaded
        )
    }

    /// Chi tiết vừa tải từ nguồn ⇒ tên / tác giả / bìa của màn; trường người dùng tự sửa giữ nguyên. Trả bộ đã dùng.
    @discardableResult
    func applySourceInfo(_ detail: NovelDetailResult) -> BookInfoEditStore.Info {
        let info = BookInfoEditStore.shared.resolve(
            bookId: localBook?.bookId ?? actualBookId, title: detail.name, author: detail.author, coverUrl: detail.cover
        )
        title = info.title
        author = info.author
        coverUrl = info.coverUrl
        return info
    }

    /// Màn giữ bản chép tên / tác giả / bìa trong `@State` ⇒ chép lại từ `Book` sau khi popup đóng.
    func syncEditedBookInfo() {
        guard let book = localBook else { return }
        if title != book.title { title = book.title }
        if author != book.author { author = book.author }
        if coverUrl != book.coverUrl { coverUrl = book.coverUrl }
    }
}
