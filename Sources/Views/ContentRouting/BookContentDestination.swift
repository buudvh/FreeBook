import SwiftUI

/// Router **duy nhất** chọn màn mở nội dung cho một cuốn sách (bất biến 5 của plan comic/video): Reader chữ, màn đọc
/// truyện tranh, màn xem phim hoặc màn nghe âm thanh.
///
/// Nhãn tham số trùng hệt `ReaderView(...)` nên 4 call site (`BookDetailView`, `ShelfView`, `ShelfSearchView`,
/// `CollectionDetailView`) chỉ đổi tên type, giữ nguyên số dòng và modifier (`.id(route.id)`).
///
/// Loại nội dung được suy **một lần** lúc tạo view và ghim bằng `@State`: cài/gỡ tiện ích giữa chừng không làm
/// màn đang mở đổi type (đổi type là SwiftUI dựng lại từ đầu, mất trạng thái đọc).
struct BookContentDestination: View {
    let launch: BookContentLaunch
    @State private var kind: ExtensionContentKind
    /// Phim ngắn nhiều tập (`ShortDramaBookStore`) — ghim lúc tạo như `kind`: dấu ghi giữa chừng (màn xem phim vừa nhận
    /// `detail`) không được đổi màn đang mở; màn xem tự chuyển sang feed (`VideoWatchHandoffHost`).
    @State private var isShortDrama: Bool

    init(
        bookId: String,
        extensionPackageId: String,
        chapterIndex: Int,
        onlineChapters: [ChapterResult],
        bookTitle: String?,
        bookAuthor: String?,
        bookCoverUrl: String?,
        bookDesc: String?,
        bookDetailUrl: String?,
        bookSourceName: String?,
        initialParagraphIndex: Int? = nil
    ) {
        self.launch = BookContentLaunch(
            bookId: bookId,
            extensionPackageId: extensionPackageId,
            chapterIndex: chapterIndex,
            onlineChapters: onlineChapters,
            bookTitle: bookTitle,
            bookAuthor: bookAuthor,
            bookCoverUrl: bookCoverUrl,
            bookDesc: bookDesc,
            bookDetailUrl: bookDetailUrl,
            bookSourceName: bookSourceName,
            initialParagraphIndex: initialParagraphIndex
        )
        let kind = Self.resolveKind(bookId: bookId, packageId: extensionPackageId)
        self._kind = State(initialValue: kind)
        self._isShortDrama = State(initialValue: kind == .video && ShortDramaBookStore.shared.isShortDrama(bookId: bookId))
    }

    /// Tiện ích đã gỡ và không còn trong catalog (vd cài từ zip) thì không tra được loại. Truyện tranh / phim đã tải
    /// offline vẫn phải mở bằng màn comic / trình phát thay vì rơi vào reader chữ.
    /// Nguồn Legado: ghi đè loại **của sách** (`book.type`, spec §13.6) thắng loại của nguồn; tiện ích JS không đổi.
    private static func resolveKind(bookId: String, packageId: String) -> ExtensionContentKind {
        BookContentKindResolver.kind(bookId: bookId, packageId: packageId)
    }

    var body: some View {
        content
            // Danh sách mở gần nhất cho lượt mở lại lúc khởi động (`ReaderSessionRestoreStore`).
            .onAppear { ReaderSessionRestoreStore.recordOpened(bookId: launch.bookId) }
            // Lượt chuyển truyện mất nguồn bỏ qua truyện đang mở màn đọc / xem / nghe (`OpenBookScreenRegistry`).
            .registersOpenBookScreen(OpenBookScreenRegistry.bookKey(launch.bookId))
    }

    @ViewBuilder
    private var content: some View {
        switch kind {
        case .comic:
            ComicReaderView(launch: launch)
        case .video:
            if isShortDrama {
                // Phim ngắn nhiều tập: feed dọc mỗi tập một trang, đúng tập + giây đã xem (Kệ, Lịch sử, Bộ sưu tập…).
                ShortDramaRouteView(launch: launch)
            } else {
                // Màn xem phim (tên, nút, tập, đề xuất…) như lối mở từ danh sách — `VideoWatchRouteView`.
                VideoWatchRouteView(launch: launch)
            }
        case .audio:
            // Màn nghe (đĩa, danh sách bài, lời) như lối mở từ danh sách — `AudioListenRouteView`.
            AudioListenRouteView(launch: launch)
        case .forum, .news:
            // Chủ đề diễn đàn / bài báo: màn đọc riêng, mở đúng trang + bài đã đọc (`chapterIndex` = trang,
            // `initialParagraphIndex` = bài — `Book.currentChapterPage` của hai loại này).
            ForumNewsReaderScreen(request: ForumNewsReaderRequest(
                kind: kind,
                packageId: launch.extensionPackageId,
                detailUrl: launch.bookDetailUrl ?? "",
                sourceName: launch.bookSourceName ?? "",
                host: launch.host,
                title: launch.bookTitle,
                coverUrl: launch.bookCoverUrl,
                author: launch.bookAuthor,
                bookId: launch.bookId,
                startPageIndex: launch.chapterIndex,
                startPostIndex: launch.initialParagraphIndex
            ), onClose: nil)
        case .text, .unsupported:
            ReaderView(
                bookId: launch.bookId,
                extensionPackageId: launch.extensionPackageId,
                chapterIndex: launch.chapterIndex,
                onlineChapters: launch.onlineChapters,
                bookTitle: launch.bookTitle,
                bookAuthor: launch.bookAuthor,
                bookCoverUrl: launch.bookCoverUrl,
                bookDesc: launch.bookDesc,
                bookDetailUrl: launch.bookDetailUrl,
                bookSourceName: launch.bookSourceName,
                initialParagraphIndex: launch.initialParagraphIndex
            )
        }
    }
}
