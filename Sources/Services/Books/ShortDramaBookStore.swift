import Foundation

/// Dấu **theo từng sách** "phim ngắn nhiều tập" (short drama): `detail` của tiện ích trả `type: "video"` (hoặc không ghi
/// `type`, tiện ích loại video) kèm `format: "short"` ⇒ mở sách (Kệ, Lịch sử, chi tiết) thì các tập chạy trong feed dọc
/// thay vì trình phát phim thường (hợp đồng tiện ích, mục "Short video feed" — plan `2026-12-16-reels-short-feed.md`).
/// `format` chỉ có trong kết quả `detail` nên phải ghi lại theo sách; không đổi shape `@Model Book` (khuôn
/// `ForumNewsBookKindStore`).
///
/// `UserDefaults` khoá `shortDramaBooks` = mảng `bookId` (chữ đầu thường ⇒ Backup tự gói). Có lock, nhớ bản đã giải mã —
/// đọc được từ thread bất kỳ. Đi theo truyện: xoá truyện (`BookStorageManager.deleteBookSideData`), đổi nguồn
/// (`BookSourceMigrator` chép / xoá).
final class ShortDramaBookStore: @unchecked Sendable {
    static let shared = ShortDramaBookStore()
    static let defaultsKey = "shortDramaBooks"

    private let lock = NSLock()
    private let defaults: UserDefaults
    private var cache: Set<String>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func isShortDrama(bookId: String) -> Bool {
        guard !bookId.isEmpty else { return false }
        lock.lock()
        defer { lock.unlock() }
        return loadLocked().contains(bookId)
    }

    /// `detail` là phim ngắn nhiều tập không: `format` = `short` và loại hiệu lực là video — `type` của detail nếu có,
    /// không thì loại của tiện ích (`packageId`).
    static func isShortDrama(type: String, format: String, packageId: String) -> Bool {
        guard format.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "short" else { return false }
        let detailType = type.trimmingCharacters(in: .whitespacesAndNewlines)
        if !detailType.isEmpty { return ExtensionContentKind(typeString: detailType) == .video }
        return ExtensionContentKind.resolveIfKnown(packageId: packageId) == .video
    }

    /// Ghi / xoá dấu theo kết quả `detail` mới nhất của sách — tiện ích đổi `format` thì lần mở sau theo bản mới.
    func noteDetail(_ detail: NovelDetailResult, bookId: String, packageId: String) {
        guard !bookId.isEmpty else { return }
        let isDrama = Self.isShortDrama(type: detail.type, format: detail.format, packageId: packageId)
        lock.lock()
        defer { lock.unlock() }
        var books = loadLocked()
        guard books.contains(bookId) != isDrama else { return }
        if isDrama {
            books.insert(bookId)
            AppLogger.shared.log("🎬 [ShortDrama] Đánh dấu phim ngắn nhiều tập: \(bookId)")
        } else {
            books.remove(bookId)
            AppLogger.shared.log("🎬 [ShortDrama] Bỏ dấu phim ngắn nhiều tập: \(bookId)")
        }
        saveLocked(books)
    }

    func remove(bookId: String) {
        lock.lock()
        defer { lock.unlock() }
        var books = loadLocked()
        guard books.remove(bookId) != nil else { return }
        saveLocked(books)
    }

    /// Đổi nguồn: truyện cũ có dấu thì truyện đích cũng có (lần mở đầu của nguồn mới chạy `detail` sẽ ghi lại đúng).
    func copy(from oldBookId: String, to newBookId: String) {
        guard !oldBookId.isEmpty, !newBookId.isEmpty, oldBookId != newBookId else { return }
        lock.lock()
        defer { lock.unlock() }
        var books = loadLocked()
        guard books.contains(oldBookId), !books.contains(newBookId) else { return }
        books.insert(newBookId)
        saveLocked(books)
    }

    // MARK: - Nội bộ (đã giữ `lock`)

    private func loadLocked() -> Set<String> {
        let stored = Set(defaults.stringArray(forKey: Self.defaultsKey) ?? [])
        // Khôi phục Backup ghi thẳng `UserDefaults` ⇒ so lại bản lưu, không tin cache mãi.
        if let cache, cache == stored { return cache }
        cache = stored
        return stored
    }

    private func saveLocked(_ books: Set<String>) {
        cache = books
        if books.isEmpty {
            defaults.removeObject(forKey: Self.defaultsKey)
        } else {
            defaults.set(books.sorted(), forKey: Self.defaultsKey)
        }
    }
}
