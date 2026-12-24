import Foundation

/// Tên / tác giả / URL bìa người dùng **tự sửa** ở popup "Chi tiết sách" (1.3.1423). Nguồn trả chi tiết mới (mở / kéo làm mới màn
/// Chi tiết, lưu mục lục…) thì trường đã sửa giữ nguyên, trường khác vẫn theo nguồn.
///
/// - Mọi chỗ chép tên / tác giả / bìa **từ nguồn** vào `Book`, `BookDetailCacheManager` hay `@State` của màn phải đi qua
///   `resolve(...)`. Chỗ ghi: `BookTransactionCoordinator.updateBookInfo(…, recordsUserEdit: true)`.
/// - Ảnh bìa chọn từ máy không cần ghi ở đây: file `covers/` đã có thì app không tải lại từ nguồn.
/// - Lưu `UserDefaults` khoá `bookInfoUserEdits` (chữ, không dấu chấm ⇒ `BackupSettingsArchiver` tự gói). Đổi nguồn chép tên +
///   tác giả (`BookSourceMigrator.copyBookScopedSettings`), xoá truyện thì xoá (`removeBookScopedSettings`,
///   `BookStorageManager.deleteBookSideData`).
final class BookInfoEditStore: @unchecked Sendable {
    static let shared = BookInfoEditStore()

    /// `nil` = trường chưa sửa.
    struct Edits: Equatable, Sendable {
        var title: String?
        var author: String?
        var coverUrl: String?
    }

    struct Info: Equatable, Sendable {
        let title: String
        let author: String
        let coverUrl: String
    }

    /// `[bookId: ["title" | "author" | "coverUrl": String]]`.
    static let defaultsKey = "bookInfoUserEdits"

    /// Đọc-sửa-ghi từ điển ⇒ tuần tự hoá (đổi nguồn / xoá truyện chạy ngoài main).
    private let lock = NSLock()

    private init() {}

    func edits(bookId: String) -> Edits {
        guard let raw = UserDefaults.standard.dictionary(forKey: Self.defaultsKey)?[bookId] as? [String: String] else {
            return Edits()
        }
        return Edits(title: raw["title"], author: raw["author"], coverUrl: raw["coverUrl"])
    }

    /// Thông tin nguồn trả về, trường người dùng đã sửa thì thay bằng bản đã sửa.
    func resolve(bookId: String, title: String, author: String, coverUrl: String) -> Info {
        let edits = edits(bookId: bookId)
        return Info(
            title: edits.title ?? title,
            author: edits.author ?? author,
            coverUrl: edits.coverUrl ?? coverUrl
        )
    }

    /// Ghi các trường khác `nil`; trường `nil` giữ như đang có.
    func record(_ edits: Edits, bookId: String) {
        guard !bookId.isEmpty, edits != Edits() else { return }
        update { table in
            var entry = table[bookId] as? [String: String] ?? [:]
            if let title = edits.title { entry["title"] = title }
            if let author = edits.author { entry["author"] = author }
            if let coverUrl = edits.coverUrl { entry["coverUrl"] = coverUrl }
            table[bookId] = entry
        }
    }

    /// Đổi nguồn: chép tên + tác giả, trường truyện đích đã sửa thì giữ của đích. Bìa theo nguồn mới nên không chép.
    func copy(from oldBookId: String, to newBookId: String) {
        guard oldBookId != newBookId else { return }
        let old = edits(bookId: oldBookId)
        let target = edits(bookId: newBookId)
        record(
            Edits(
                title: target.title == nil ? old.title : nil,
                author: target.author == nil ? old.author : nil
            ),
            bookId: newBookId
        )
    }

    func remove(bookId: String) {
        update { $0[bookId] = nil }
    }

    private func update(_ change: (inout [String: Any]) -> Void) {
        lock.lock()
        defer { lock.unlock() }
        var table = UserDefaults.standard.dictionary(forKey: Self.defaultsKey) ?? [:]
        let hadEntries = !table.isEmpty
        change(&table)
        guard hadEntries || !table.isEmpty else { return }
        UserDefaults.standard.set(table, forKey: Self.defaultsKey)
    }
}
