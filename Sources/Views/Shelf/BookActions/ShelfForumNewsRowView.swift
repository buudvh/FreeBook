import SwiftUI

/// Hàng chủ đề diễn đàn / bài báo trên Kệ sách + Lịch sử, dáng như hàng của Khám phá (`ForumNewsListRow`) — 1.3.1311,
/// anh Bửu: "Kiểu hiển thị của tin tức và diễn đàn ở kệ sách làm cho giống ở khám phá" (mockup
/// https://claude.ai/artifact/UnujFWxQJqWoxesaPnLM2J). Trước đó vẽ như truyện: bìa đứng 50×70 + tác giả + nguồn.
/// - **Chủ đề**: avatar tròn 30 (bìa đã lưu; không có ⇒ hình người) · tên đậm 2 dòng · "tác giả · nguồn" ·
///   "Đang đọc: Trang i/N".
/// - **Bài báo**: tên 3 dòng · "tác giả · nguồn" · ảnh 84×60 bên phải (không ảnh ⇒ chỉ chữ, như Khám phá).
///
/// `Book` không lưu số trả lời, lượt xem, giờ đăng, ván nên hàng không có các mục đó; không mờ "đã đọc" (mục nào trên Kệ
/// cũng đã mở). Ghim ⇒ 📌 cam đầu tên như chủ đề ghim ở Khám phá (thay huy hiệu ghim góc bìa). Cỡ chữ cố định như
/// Khám phá, không theo nấc cỡ dòng (`BookListRowSize` chỉ đổi lề panel). Chữ dịch theo `BookDisplayTranslation` như
/// hàng truyện của Kệ.
struct ShelfForumNewsRowView: View {
    let book: Book
    /// `.forum` hoặc `.news` (`kind(of:)`).
    let kind: ExtensionContentKind

    /// Loại diễn đàn / tin tức của sách: loại theo sách (`ForumNewsBookKindStore` — item `type: forum|news` của tiện ích
    /// khác loại) trước, rồi loại tiện ích; loại khác ⇒ `nil` (vẽ hàng truyện).
    static func kind(of book: Book) -> ExtensionContentKind? {
        let kind = ForumNewsBookKindStore.shared.kind(bookId: book.bookId)
            ?? ExtensionContentKind.resolve(packageId: book.extensionPackageId)
        return kind.isForumNews ? kind : nil
    }

    var body: some View {
        let options = BookDisplayTranslation.listOptions(for: book)
        HStack(spacing: 8) {
            if kind == .news {
                newsRow(options)
            } else {
                threadRow(options)
            }
            NewChapterBadgeView(bookId: book.bookId)
        }
        .padding(.vertical, 2)
    }

    // MARK: - Chủ đề

    private func threadRow(_ options: BookDisplayTranslation.Options) -> some View {
        HStack(alignment: .top, spacing: 10) {
            avatar
            VStack(alignment: .leading, spacing: 3) {
                title(options)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(2)
                metaLine(options)
                let progress = BookListRowSize.progressLabel(
                    kind: .forum,
                    chapterIndex: book.currentChapterIndex,
                    chapterTitle: book.currentChapterTitle,
                    options: options
                )
                Text("Đang đọc: \(progress)")
                    .font(.caption2)
                    .foregroundColor(.primary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var avatar: some View {
        if book.coverUrl.isEmpty {
            Circle()
                .fill(Color(.tertiarySystemFill))
                .frame(width: 30, height: 30)
                .overlay {
                    Image(systemName: "person.fill")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
        } else {
            BookCoverView(
                bookId: book.bookId,
                coverUrl: book.coverUrl,
                width: 30,
                height: 30,
                host: book.coverHost,
                extensionPackageId: book.extensionPackageId
            )
            .clipShape(Circle())
        }
    }

    // MARK: - Bài báo

    private func newsRow(_ options: BookDisplayTranslation.Options) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                title(options)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(3)
                metaLine(options)
            }
            Spacer(minLength: 4)
            if !book.coverUrl.isEmpty {
                BookCoverView(
                    bookId: book.bookId,
                    coverUrl: book.coverUrl,
                    width: 84,
                    height: 60,
                    host: book.coverHost,
                    extensionPackageId: book.extensionPackageId
                )
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }
        }
    }

    // MARK: - Dùng chung

    /// Tên đã dịch; ghim ⇒ 📌 cam đầu dòng (một dòng chảy như chữ thường, giống `ForumNewsListRow.threadTitle`).
    private func title(_ options: BookDisplayTranslation.Options) -> Text {
        let name = Text(BookDisplayTranslation.title(book.title, options))
        guard book.isPinned else { return name }
        return Text(Image(systemName: "pin.fill")).foregroundColor(.orange) + Text(" ") + name
    }

    /// "tác giả · nguồn" — bỏ phần rỗng; cả hai rỗng ⇒ không có dòng.
    @ViewBuilder
    private func metaLine(_ options: BookDisplayTranslation.Options) -> some View {
        let parts = [BookDisplayTranslation.author(book.author, options), book.sourceName]
            .filter { !$0.isEmpty }
        if !parts.isEmpty {
            Text(parts.joined(separator: " · "))
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
    }
}
