import Foundation
import Observation

/// Thứ tự **tự xếp** của nhóm "Đang ghim" trên Kệ sách (kéo thả ở sheet "Sắp xếp lại" — `PinnedBooksReorderSheet`).
///
/// `Book` không có trường thứ tự và repo không có migration plan ⇒ **không** đổi `@Model`: thứ tự là một mảng `bookId`
/// trong `UserDefaults` khoá `shelfPinnedOrder` (chữ đầu thường, không dấu chấm ⇒ Sao lưu tự gói như `nsfwMarkedBookIds`).
///
/// Luật:
/// - Ghim mới (`BookTransactionCoordinator.setPinned(true)` với truyện chưa ghim) ⇒ lên **đầu** nhóm ghim.
/// - Bỏ ghim / rời kệ (mọi chỗ coordinator hạ `isPinned`) / xoá truyện (`BookStorageManager.deleteBookSideData`) ⇒ bỏ
///   khỏi danh sách.
/// - Truyện đang ghim mà chưa có trong danh sách (ghim từ bản cũ, khôi phục sao lưu) ⇒ đứng **sau** các truyện đã có thứ
///   tự, giữ thứ tự đọc gần nhất của `@Query` (`sorted` xếp ổn định theo cặp hạng + vị trí cũ).
/// - Đổi nguồn ⇒ truyện cũ đang ghim thì truyện mới cũng ghim và chen ngay sau truyện cũ
///   (`BookTransactionCoordinator.inheritPinnedState`, sau mốc chốt); truyện cũ bỏ ở lượt dọn
///   (`BookSourceMigrator.removeBookScopedSettings`) ⇒ truyện mới đứng đúng chỗ cũ.
///
/// Khuôn `NsfwBookMarkStore`: đọc được từ thread bất kỳ (`ShelfBookPartition` chạy trong `body`), mảng sau `NSLock`,
/// `revision` là phần `@Observable` ⇒ Kệ đọc `orderedIds` trong `body` thì kéo thả xong vẽ lại ngay (thứ tự không nằm trong
/// SwiftData nên `@Query` không báo). **Ghi chỉ trên main** — tầng nền gọi qua `MainActor.run` / `Task { @MainActor }`.
/// Đọc khoá lúc khởi tạo và sau khi khôi phục sao lưu (`reloadFromDefaults` — bước khôi phục cài đặt ghi thẳng `UserDefaults`).
@Observable
final class PinnedBookOrderStore: @unchecked Sendable {
    static let shared = PinnedBookOrderStore()

    static let defaultsKey = "shelfPinnedOrder"

    private let lock = NSLock()
    @ObservationIgnored private var order: [String]
    /// Tăng mỗi lần đổi thứ tự — chỉ để Observation báo View vẽ lại.
    private var revision = 0

    private init() {
        order = UserDefaults.standard.stringArray(forKey: Self.defaultsKey) ?? []
    }

    /// Bản chụp thứ tự (đầu mảng = đầu nhóm ghim) — đọc **một lần** trước khi xếp.
    var orderedIds: [String] {
        _ = revision
        lock.lock()
        defer { lock.unlock() }
        return order
    }

    // MARK: - Ghi (main)

    /// Khôi phục sao lưu vừa ghi khoá `shelfPinnedOrder` (bước khôi phục cài đặt, cuối `BackupRestoreWorker.run`) ⇒ đọc lại
    /// vào RAM. Không vậy thì lần ghim / bỏ ghim / xếp / xoá kế tiếp trước khi mở lại app ghi thứ tự cũ trong RAM đè lên bản
    /// vừa khôi phục (mất hẳn) — kể cả thứ tự mà đường dự phòng `BackupLibraryWriter` (`setPinned`) ghi trước bước đó.
    func reloadFromDefaults() {
        let stored = UserDefaults.standard.stringArray(forKey: Self.defaultsKey) ?? []
        lock.lock()
        let changed = stored != order
        if changed { order = stored }
        lock.unlock()
        if changed { revision &+= 1 }
    }

    /// Vừa ghim ⇒ lên đầu nhóm ghim.
    func moveToFront(bookId: String) {
        guard !bookId.isEmpty else { return }
        update { ids in
            ids.removeAll { $0 == bookId }
            ids.insert(bookId, at: 0)
        }
    }

    /// Bỏ ghim / rời kệ / xoá truyện.
    func remove(bookIds: [String]) {
        let removed = Set(bookIds)
        guard !removed.isEmpty else { return }
        update { ids in ids.removeAll { removed.contains($0) } }
    }

    func remove(bookId: String) {
        remove(bookIds: [bookId])
    }

    /// Kéo thả xong ở sheet "Sắp xếp lại": `previousVisible` = các truyện ghim sheet đang hiện (đã qua lọc NSFW + lọc loại)
    /// theo thứ tự cũ, `newVisible` = cùng các truyện đó theo thứ tự mới. Truyện ghim đang ẩn **giữ nguyên chỗ**: thứ tự
    /// mới chỉ lấp lại đúng các ô mà truyện đang hiện từng đứng — ghi mỗi phần đang hiện thì truyện ẩn mất thứ tự.
    func applyVisibleOrder(previousVisible: [String], newVisible: [String]) {
        guard previousVisible.count == newVisible.count, Set(previousVisible) == Set(newVisible) else { return }
        let visible = Set(newVisible)
        update { ids in
            // Truyện đang hiện mà chưa có thứ tự đứng sau mọi truyện đã có (đúng chỗ của chúng trên Kệ) ⇒ nối đuôi theo
            // thứ tự đang hiện; khi đó các ô của phần đang hiện trong `ids` xếp đúng như `previousVisible`.
            for id in previousVisible where !ids.contains(id) {
                ids.append(id)
            }
            var next = newVisible.makeIterator()
            for index in ids.indices where visible.contains(ids[index]) {
                if let id = next.next() { ids[index] = id }
            }
        }
    }

    /// Đổi nguồn, truyện mới vừa được ghim theo truyện cũ (`BookTransactionCoordinator.inheritPinnedState`): chen ngay sau
    /// truyện cũ (truyện cũ bỏ ở lượt dọn ⇒ truyện mới đứng đúng chỗ cũ). Truyện cũ chưa có thứ tự ⇒ truyện mới cũng không
    /// (cùng xếp theo đọc gần nhất như truyện cũ); mục cũ còn sót của truyện mới bị thay.
    func copyPosition(from oldBookId: String, to newBookId: String) {
        guard !oldBookId.isEmpty, !newBookId.isEmpty, oldBookId != newBookId else { return }
        update { ids in
            ids.removeAll { $0 == newBookId }
            guard let index = ids.firstIndex(of: oldBookId) else { return }
            ids.insert(newBookId, at: index + 1)
        }
    }

    private func update(_ change: (inout [String]) -> Void) {
        lock.lock()
        var ids = order
        change(&ids)
        let changed = ids != order
        if changed { order = ids }
        lock.unlock()
        guard changed else { return }
        UserDefaults.standard.set(ids, forKey: Self.defaultsKey)
        revision &+= 1
    }

    // MARK: - Xếp

    /// Xếp `items` theo `order`: truyện có thứ tự lên trước theo hạng, truyện chưa có giữ thứ tự cũ (đọc gần nhất). Ổn định
    /// (khoá phụ = vị trí cũ) vì `sorted(by:)` của Swift không ổn định.
    static func sorted<Item>(_ items: [Item], order: [String], id: (Item) -> String) -> [Item] {
        guard items.count > 1, !order.isEmpty else { return items }
        var rank: [String: Int] = [:]
        for (index, bookId) in order.enumerated() where rank[bookId] == nil {
            rank[bookId] = index
        }
        return items.enumerated()
            .map { (rank: rank[id($0.element)] ?? Int.max, offset: $0.offset, item: $0.element) }
            .sorted { ($0.rank, $0.offset) < ($1.rank, $1.offset) }
            .map(\.item)
    }
}
