import Foundation
import SwiftData

@MainActor
public final class BookTransactionCoordinator {
    public static let shared = BookTransactionCoordinator()

    private init() {}

    @discardableResult
    public func addBookToShelf(command: AddBookToShelfCommand, in context: ModelContext) -> Result<Book, Error> {
        let bookId = command.bookId
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
        descriptor.fetchLimit = 1

        let book: Book
        if let existing = try? context.fetch(descriptor).first {
            book = existing
            book.title = command.title
            book.author = command.author
            book.coverUrl = command.coverUrl
            book.desc = command.desc
            book.detailUrl = command.detailUrl
            book.sourceName = command.sourceName
            book.sourceUrl = command.sourceUrl
            book.extensionPackageId = command.extensionPackageId
            if let h = command.host { book.host = h }
            book.isOnShelf = command.isOnShelf
            book.isHistory = command.isHistory
            book.lastReadDate = command.lastReadDate ?? Date()
            if !command.isOnShelf {
                // Truyện tụt khỏi kệ (đổi nguồn, khôi phục backup…) thì không được giữ bộ sưu tập cũ.
                book.collections = []
                book.isPinned = false
            }
        } else {
            book = Book(
                bookId: command.bookId,
                title: command.title,
                author: command.author,
                coverUrl: command.coverUrl,
                desc: command.desc,
                detailUrl: command.detailUrl,
                sourceName: command.sourceName,
                sourceUrl: command.sourceUrl,
                extensionPackageId: command.extensionPackageId,
                currentChapterIndex: command.currentChapterIndex,
                currentChapterPage: command.currentChapterPage,
                currentChapterTitle: command.currentChapterTitle,
                isOnShelf: command.isOnShelf,
                isHistory: command.isHistory,
                host: command.host
            )
            book.lastReadDate = command.lastReadDate ?? Date()
            context.insert(book)
        }

        do {
            try context.save()
            // Tụt khỏi kệ ⇒ không còn ghim (khối trên) ⇒ bỏ khỏi thứ tự tự xếp của nhóm ghim.
            if !command.isOnShelf { PinnedBookOrderStore.shared.remove(bookId: bookId) }
            return .success(book)
        } catch {
            return .failure(BookTransactionError.saveFailed(error.localizedDescription))
        }
    }

    @discardableResult
    public func updateBookMetadata(
        bookId: String,
        title: String,
        author: String,
        coverUrl: String,
        desc: String,
        host: String,
        in context: ModelContext
    ) -> Result<Void, Error> {
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
        descriptor.fetchLimit = 1
        guard let book = try? context.fetch(descriptor).first else {
            return .failure(BookTransactionError.bookNotFound(bookId))
        }
        // Trường người dùng tự sửa ở "Chi tiết sách" không theo nguồn.
        let info = BookInfoEditStore.shared.resolve(bookId: bookId, title: title, author: author, coverUrl: coverUrl)
        book.title = info.title
        book.author = info.author
        book.coverUrl = info.coverUrl
        book.desc = desc
        // `detail` không trả host là chuyện thường (hợp đồng extension không có trường này) — `""` không được xoá
        // host đã lưu: các fallback `chapter host → book host → source` sau đó sẽ không bao giờ chạy tới.
        if !host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { book.host = host }
        do {
            try context.save()
            return .success(())
        } catch {
            return .failure(BookTransactionError.saveFailed(error.localizedDescription))
        }
    }

    /// Người dùng tự sửa thông tin truyện. Tính lại luôn `titleTrans`/`authorTrans` theo đúng công thức
    /// `BookTitleTranslationMigrator.searchTranslations` (phồn → giản của truyện rồi dịch), vì tìm trên kệ đọc hai field đó.
    /// `recordsUserEdit`: ghi trường vừa đổi vào `BookInfoEditStore` để nguồn không đè lại (khôi phục sao lưu thì không ghi).
    @discardableResult
    public func updateBookInfo(
        command: EditBookInfoCommand, recordsUserEdit: Bool = false, in context: ModelContext
    ) -> Result<Void, Error> {
        let bookId = command.bookId
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
        descriptor.fetchLimit = 1
        guard let book = try? context.fetch(descriptor).first else {
            return .failure(BookTransactionError.bookNotFound(bookId))
        }
        let edits = BookInfoEditStore.Edits(
            title: book.title == command.title ? nil : command.title,
            author: book.author == command.author ? nil : command.author,
            coverUrl: book.coverUrl == command.coverUrl ? nil : command.coverUrl
        )
        book.title = command.title
        book.author = command.author
        book.coverUrl = command.coverUrl
        let search = BookTitleTranslationMigrator.searchTranslations(
            title: command.title, author: command.author, bookId: bookId, packageId: book.extensionPackageId
        )
        book.titleTrans = search.title
        book.authorTrans = search.author
        do {
            try context.save()
            if recordsUserEdit { BookInfoEditStore.shared.record(edits, bookId: bookId) }
            // Màn Chi tiết ưu tiên bản nhớ 5 phút hơn `Book` ⇒ không sửa cùng lúc là mở lại thấy tên cũ.
            BookDetailCacheManager.shared.updateInfo(
                for: bookId, title: command.title, author: command.author, coverUrl: command.coverUrl
            )
            return .success(())
        } catch {
            return .failure(BookTransactionError.saveFailed(error.localizedDescription))
        }
    }

    /// Làm mới `titleTrans`/`authorTrans` lúc mở truyện (Reader / màn Chi tiết).
    ///
    /// Trước 1.3.334 hai màn đó tự gọi `BookTitleTranslationMigrator.refreshTranslations` rồi
    /// `try? modelContext.save()` — ghi SwiftData ngay trong tầng View, đúng cái luật
    /// `VIEW_SWIFTDATA_MUTATION` cấm. Giờ transaction thuộc coordinator, còn công thức dịch vẫn ở
    /// migrator. Trả `.success(false)` khi không có gì đổi (không mở transaction rỗng).
    @discardableResult
    public func refreshTitleTranslations(bookId: String, in context: ModelContext) -> Result<Bool, Error> {
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
        descriptor.fetchLimit = 1
        guard let book = try? context.fetch(descriptor).first else {
            return .failure(BookTransactionError.bookNotFound(bookId))
        }
        guard BookTitleTranslationMigrator.refreshTranslations(for: book) else {
            return .success(false)
        }
        do {
            try context.save()
            return .success(true)
        } catch {
            return .failure(BookTransactionError.saveFailed(error.localizedDescription))
        }
    }

    @discardableResult
    public func setOnShelf(bookId: String, isOnShelf: Bool, in context: ModelContext) -> Result<Void, Error> {
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
        descriptor.fetchLimit = 1
        guard let book = try? context.fetch(descriptor).first else {
            return .failure(BookTransactionError.bookNotFound(bookId))
        }
        book.isOnShelf = isOnShelf
        book.isHistory = false
        book.lastReadDate = Date()
        // Giữ bất biến "trong bộ sưu tập ⇒ ở trên kệ" kể cả khi có caller hạ cờ qua hàm này.
        if !isOnShelf {
            book.collections = []
            book.isPinned = false
        }
        do {
            try context.save()
            if !isOnShelf { PinnedBookOrderStore.shared.remove(bookId: bookId) }
            return .success(())
        } catch {
            return .failure(BookTransactionError.saveFailed(error.localizedDescription))
        }
    }

    @discardableResult
    public func removeFromShelf(bookId: String, in context: ModelContext) -> Result<Void, Error> {
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
        descriptor.fetchLimit = 1
        guard let book = try? context.fetch(descriptor).first else {
            return .failure(BookTransactionError.bookNotFound(bookId))
        }
        book.isOnShelf = false
        // Tiện ích tắt "Lưu lịch sử" (`ExtensionHistoryPolicy`): không ghi mới vào Lịch sử; cờ cũ giữ nguyên.
        if ExtensionHistoryPolicy.recordsHistory(packageId: book.extensionPackageId) {
            book.isHistory = true
        }
        book.lastReadDate = Date()
        // Bất biến "truyện trong bộ sưu tập luôn ở trên kệ": rời kệ là rời hết bộ sưu tập. Không xoá
        // `BookCollection` nào — chỉ tháo liên kết.
        book.collections = []
        book.isPinned = false
        do {
            try context.save()
            PinnedBookOrderStore.shared.remove(bookId: bookId)
            return .success(())
        } catch {
            return .failure(BookTransactionError.saveFailed(error.localizedDescription))
        }
    }

    /// Ghim/bỏ ghim truyện lên đầu kệ. Cùng khuôn với `ExtensionTransactionCoordinator.togglePinned`.
    @discardableResult
    public func setPinned(bookId: String, isPinned: Bool, in context: ModelContext) -> Result<Void, Error> {
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
        descriptor.fetchLimit = 1
        guard let book = try? context.fetch(descriptor).first else {
            return .failure(BookTransactionError.bookNotFound(bookId))
        }
        let wasPinned = book.isPinned
        book.isPinned = isPinned
        do {
            try context.save()
            // Thứ tự tự xếp của nhóm ghim: ghim mới lên đầu, bỏ ghim thì bỏ khỏi danh sách.
            if !isPinned {
                PinnedBookOrderStore.shared.remove(bookId: bookId)
            } else if !wasPinned {
                PinnedBookOrderStore.shared.moveToFront(bookId: bookId)
            }
            return .success(())
        } catch {
            return .failure(BookTransactionError.saveFailed(error.localizedDescription))
        }
    }

    @discardableResult
    public func setCurrentChapterIndex(bookId: String, index: Int, in context: ModelContext) -> Result<Void, Error> {
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
        descriptor.fetchLimit = 1
        guard let book = try? context.fetch(descriptor).first else {
            return .failure(BookTransactionError.bookNotFound(bookId))
        }
        book.currentChapterIndex = index
        book.lastReadDate = Date()
        do {
            try context.save()
            return .success(())
        } catch {
            return .failure(BookTransactionError.saveFailed(error.localizedDescription))
        }
    }

    /// Bỏ truyện khỏi danh sách Lịch sử mà vẫn giữ trên kệ. Trước 1.3.328 `ShelfView` gán thẳng
    /// `book.isHistory` rồi `modelContext.save()` — vi phạm luật View-SwiftData, giờ đi qua đây.
    @discardableResult
    public func setHistory(bookId: String, isHistory: Bool, in context: ModelContext) -> Result<Void, Error> {
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
        descriptor.fetchLimit = 1
        guard let book = try? context.fetch(descriptor).first else {
            return .failure(BookTransactionError.bookNotFound(bookId))
        }
        book.isHistory = isHistory
        do {
            try context.save()
            return .success(())
        } catch {
            return .failure(BookTransactionError.saveFailed(error.localizedDescription))
        }
    }

    /// Đổi nguồn vào truyện **đã có** trên máy (1.3.689): `progress != nil` ⇒ lấy tiến độ của truyện cũ (đọc gần hơn),
    /// đoạn về 0 như lúc tạo truyện mới. Cờ kệ/lịch sử chỉ được **bật** thêm, không bao giờ hạ.
    @discardableResult
    public func mergeSourceChangeState(
        bookId: String,
        progress: (chapterIndex: Int, chapterTitle: String)?,
        isOnShelf: Bool,
        isHistory: Bool,
        in context: ModelContext
    ) -> Result<Void, Error> {
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
        descriptor.fetchLimit = 1
        guard let book = try? context.fetch(descriptor).first else {
            return .failure(BookTransactionError.bookNotFound(bookId))
        }
        if let progress {
            book.currentChapterIndex = progress.chapterIndex
            book.currentChapterPage = 0
            book.currentChapterTitle = progress.chapterTitle
            book.lastReadDate = Date()
        }
        if isOnShelf { book.isOnShelf = true }
        if isHistory { book.isHistory = true }
        do {
            try context.save()
            return .success(())
        } catch {
            return .failure(BookTransactionError.saveFailed(error.localizedDescription))
        }
    }

    @discardableResult
    public func deleteBook(bookId: String, in context: ModelContext) -> Result<Void, Error> {
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
        descriptor.fetchLimit = 1
        if let book = try? context.fetch(descriptor).first {
            context.delete(book)
            do {
                try context.save()
                return .success(())
            } catch {
                return .failure(BookTransactionError.saveFailed(error.localizedDescription))
            }
        }
        return .success(())
    }

    @discardableResult
    public func insertChapterDTO(
        bookId: String,
        title: String,
        url: String,
        index: Int,
        isCached: Bool = false,
        offset: Int64 = 0,
        length: Int64 = 0,
        titleTrans: String? = nil,
        in context: ModelContext
    ) -> Result<Void, Error> {
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
        descriptor.fetchLimit = 1
        guard let book = try? context.fetch(descriptor).first else {
            return .failure(BookTransactionError.bookNotFound(bookId))
        }
        let chapId = Chapter.generateId(bookId: bookId, url: url, index: index)
        let chapter = Chapter(
            id: chapId,
            bookId: bookId,
            title: title,
            url: url,
            index: index,
            isCached: isCached,
            offset: offset,
            length: length,
            titleTrans: titleTrans
        )
        chapter.book = book
        context.insert(chapter)
        do {
            try context.save()
            return .success(())
        } catch {
            return .failure(BookTransactionError.saveFailed(error.localizedDescription))
        }
    }

    @discardableResult
    public func updateChapterTitleTranslations(bookId: String, translations: [String: String], in context: ModelContext) -> Result<Void, Error> {
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
        descriptor.fetchLimit = 1
        guard let book = try? context.fetch(descriptor).first else {
            return .failure(BookTransactionError.bookNotFound(bookId))
        }
        for chap in book.chapters {
            if let trans = translations[chap.id] {
                chap.titleTrans = trans
            }
        }
        do {
            try context.save()
            return .success(())
        } catch {
            return .failure(BookTransactionError.saveFailed(error.localizedDescription))
        }
    }
}
