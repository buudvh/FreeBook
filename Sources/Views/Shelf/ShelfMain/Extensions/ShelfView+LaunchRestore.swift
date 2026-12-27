import SwiftUI

/// Mở lại mục đọc/xem gần nhất lúc khởi động (Cài đặt › Đọc & Nghe › Mở lại truyện đọc gần nhất). Kệ là nơi giữ
/// `fullScreenCover` của màn đọc ở tab gốc, nên lượt mở lại đi đúng lối bấm truyện trên Kệ: chương
/// `Book.currentChapterIndex`, vị trí `nil` ⇒ màn chữ về đoạn đã lưu, truyện tranh về ảnh, phim về giây
/// (`BookContentDestination` chọn màn). TTS đang đọc lúc tắt app thì tiến độ đã thuộc TTS ⇒ mở đúng đoạn TTS, không tự
/// phát. Danh sách mở gần nhất, công tắc và chốt chống vòng lặp crash ở `ReaderSessionRestoreStore`.
extension ShelfView {
    /// Gọi ở `onAppear` của Kệ; chỉ lượt đầu tiên của tiến trình có tác dụng.
    @MainActor
    func restoreReaderSessionIfNeeded() {
        guard let recentIds = ReaderSessionRestoreStore.takeLaunchCandidates() else { return }
        // App được mở để xem một link vừa chia sẻ ⇒ mở link đó, không mở lại truyện đọc dở.
        guard !IncomingShareCoordinator.shared.hasPendingLink else { return }
        // `@Query` lấy cả truyện NSFW bị ẩn ⇒ tra ở đây được, rồi bỏ NSFW bằng đúng luật Kệ dùng để ẩn.
        let candidates: [Book]
        if recentIds.isEmpty {
            // Chưa có danh sách (lần đầu sau khi cài bản có tính năng): dự phòng theo Lịch sử đọc. `isHistory` bật mỗi
            // lần tiến độ được ghi (cả truyện trên kệ đã đọc); `allBooks` đã xếp `lastReadDate` giảm dần.
            candidates = allBooks.filter(\.isHistory)
            AppLogger.shared.log("↩️ [ReaderRestore] Chưa có danh sách mở gần nhất ⇒ dự phòng theo Lịch sử đọc")
        } else {
            let booksById = Dictionary(allBooks.map { ($0.bookId, $0) }, uniquingKeysWith: { first, _ in first })
            candidates = recentIds.compactMap { booksById[$0] }
        }
        var skippedNsfw = 0
        var target: Book?
        for book in candidates {
            // Bản ghi mồ côi (tiện ích tắt lưu lịch sử, không trên kệ): không hiện ở đâu và bị dọn lúc mở app.
            guard book.isOnShelf || book.isHistory || book.isLocalBook else { continue }
            if RepositoryFilterPolicy.isNsfwBook(bookId: book.bookId, packageId: book.extensionPackageId) {
                skippedNsfw += 1
                continue
            }
            target = book
            break
        }
        guard let book = target else {
            AppLogger.shared.log("↩️ [ReaderRestore] Không có mục gần đây để mở lại (bỏ qua \(skippedNsfw) mục NSFW)")
            return
        }
        let route = ShelfReaderRoute(
            bookId: book.bookId,
            extensionPackageId: book.extensionPackageId,
            chapterIndex: book.currentChapterIndex,
            paragraphIndex: nil,
            detailUrl: book.detailUrl,
            sourceName: book.sourceName
        )
        ReaderSessionRestoreStore.beginRestoreAttempt(bookId: book.bookId)
        AppLogger.shared.log(
            "↩️ [ReaderRestore] Mở lại mục gần nhất: chương \(book.currentChapterIndex), vị trí \(book.currentChapterPage), bỏ qua \(skippedNsfw) mục NSFW"
        )
        Task { @MainActor in
            // Một nhịp cho cây view lúc khởi động dựng xong: đặt cover ngay lượt mount đầu có thể bị SwiftUI bỏ qua.
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard readerPresentationRoute == nil else {
                // Người dùng đã kịp mở thứ khác ⇒ thôi, không tính là lượt thử.
                ReaderSessionRestoreStore.finishRestoreAttempt()
                return
            }
            readerPresentationRoute = route
            try? await Task.sleep(nanoseconds: ReaderSessionRestoreStore.survivalDelayNanoseconds)
            ReaderSessionRestoreStore.finishRestoreAttempt()
        }
    }
}
