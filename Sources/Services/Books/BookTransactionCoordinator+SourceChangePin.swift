import Foundation
import SwiftData

/// Đổi nguồn (`BookSourceChangeCoordinator`) giữ trạng thái **ghim** của truyện: truyện cũ đang ghim ⇒ truyện đích cũng ghim
/// và đứng đúng chỗ của truyện cũ trong nhóm "Đang ghim" (`PinnedBookOrderStore.copyPosition` chen ngay sau truyện cũ; truyện
/// cũ bỏ khỏi thứ tự ở lượt dọn). Trước đây lượt đổi nguồn chỉ chép vị trí thứ tự mà truyện mới không bao giờ được ghim — ghim
/// lại thì `setPinned` coi là ghim mới ⇒ lên đầu nhóm, vị trí đã chép mất tác dụng.
extension BookTransactionCoordinator {
    /// Gọi sau mốc chốt, khi truyện cũ còn trong CSDL (xoá ở lượt dọn). Không làm gì khi: truyện cũ không ghim, truyện đích đã
    /// ghim sẵn (dùng lại truyện có sẵn — giữ chỗ của nó), truyện đích không ở kệ.
    @discardableResult
    public func inheritPinnedState(from oldBookId: String, to newBookId: String, in context: ModelContext) -> Result<Void, Error> {
        guard oldBookId != newBookId else { return .success(()) }
        var oldDescriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == oldBookId })
        oldDescriptor.fetchLimit = 1
        guard let oldBook = try? context.fetch(oldDescriptor).first, oldBook.isPinned else { return .success(()) }
        var newDescriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == newBookId })
        newDescriptor.fetchLimit = 1
        guard let newBook = try? context.fetch(newDescriptor).first else {
            return .failure(BookTransactionError.bookNotFound(newBookId))
        }
        guard !newBook.isPinned, newBook.isOnShelf else { return .success(()) }
        newBook.isPinned = true
        do {
            try context.save()
            PinnedBookOrderStore.shared.copyPosition(from: oldBookId, to: newBookId)
            return .success(())
        } catch {
            return .failure(BookTransactionError.saveFailed(error.localizedDescription))
        }
    }
}
