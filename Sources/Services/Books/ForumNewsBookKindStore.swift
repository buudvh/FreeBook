import Foundation

/// Loại **theo từng sách** của chủ đề diễn đàn / bài báo mở từ item `type: "forum"` / `"news"` của một tiện ích **khác
/// loại** (hợp đồng vbook: LOFTER `type: novel` có `posts.js`, item `type: "forum"`). Loại của sách thường suy từ tiện ích
/// (`ExtensionContentKind.resolve`); sách kiểu này cần ghi lại, kẻo mở từ Kệ / Lịch sử lại rơi vào Reader chữ
/// (plan `2026-12-10-plan-forum-news-extension.md` bước 2). Không đổi shape `@Model Book` (khuôn `LegadoBookTypeOverride`).
///
/// `UserDefaults` khoá `forumNewsBookKinds` = `[bookId: "forum" | "news"]` (chữ đầu thường ⇒ Backup tự gói). Chỉ ghi khi
/// loại của item khác loại của tiện ích. Có lock, nhớ bản đã giải mã — `BookContentKindResolver` gọi từ thread bất kỳ.
/// Đi theo truyện: xoá truyện (`BookStorageManager.deleteBookSideData`), đổi nguồn (`BookSourceMigrator` chép / xoá).
final class ForumNewsBookKindStore: @unchecked Sendable {
    static let shared = ForumNewsBookKindStore()
    static let defaultsKey = "forumNewsBookKinds"

    private let lock = NSLock()
    private let defaults: UserDefaults
    private var cache: [String: String]?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func kind(bookId: String) -> ExtensionContentKind? {
        guard !bookId.isEmpty else { return nil }
        lock.lock()
        defer { lock.unlock() }
        return loadLocked()[bookId].flatMap { ExtensionContentKind.itemKind($0) }
    }

    /// Ghi loại của sách mở từ một item diễn đàn / tin tức. Loại trùng loại tiện ích ⇒ xoá dấu (không cần nhớ).
    func record(_ kind: ExtensionContentKind, bookId: String, packageId: String) {
        guard !bookId.isEmpty, kind.isForumNews else { return }
        let extensionKind = ExtensionContentKind.resolveIfKnown(packageId: packageId)
        lock.lock()
        defer { lock.unlock() }
        var table = loadLocked()
        let value: String? = extensionKind == kind ? nil : kind.rawValue
        guard table[bookId] != value else { return }
        table[bookId] = value
        saveLocked(table)
    }

    func remove(bookId: String) {
        lock.lock()
        defer { lock.unlock() }
        var table = loadLocked()
        guard table.removeValue(forKey: bookId) != nil else { return }
        saveLocked(table)
    }

    /// Đổi nguồn: truyện đích chưa có dấu thì chép dấu của truyện cũ.
    func copy(from oldBookId: String, to newBookId: String) {
        guard !oldBookId.isEmpty, !newBookId.isEmpty, oldBookId != newBookId else { return }
        lock.lock()
        defer { lock.unlock() }
        var table = loadLocked()
        guard let value = table[oldBookId], table[newBookId] == nil else { return }
        table[newBookId] = value
        saveLocked(table)
    }

    // MARK: - Nội bộ (đã giữ `lock`)

    private func loadLocked() -> [String: String] {
        let stored = defaults.dictionary(forKey: Self.defaultsKey) as? [String: String] ?? [:]
        // Khôi phục Backup ghi thẳng `UserDefaults` ⇒ so lại bản lưu, không tin cache mãi.
        if let cache, cache == stored { return cache }
        cache = stored
        return stored
    }

    private func saveLocked(_ table: [String: String]) {
        cache = table
        if table.isEmpty {
            defaults.removeObject(forKey: Self.defaultsKey)
        } else {
            defaults.set(table, forKey: Self.defaultsKey)
        }
    }
}
