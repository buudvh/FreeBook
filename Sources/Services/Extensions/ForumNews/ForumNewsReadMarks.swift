import Foundation

/// Dấu "đã đọc" của chủ đề / bài báo trong danh sách (mockup F1 / F2: hàng đã mở hiện mờ, ghi "đã đọc"). Nhớ theo
/// (tiện ích, link) — `BookIdUtils.make` — trong `UserDefaults` `forumNewsReadMarks` (mảng, mới nhất cuối, trần
/// `maxEntries`). Có lock + cache; danh sách đọc trong `body` nên tra phải rẻ (Set trong RAM).
final class ForumNewsReadMarks: @unchecked Sendable {
    static let shared = ForumNewsReadMarks()
    static let defaultsKey = "forumNewsReadMarks"
    private static let maxEntries = 2000

    private let lock = NSLock()
    private let defaults: UserDefaults
    private var order: [String]?
    private var set: Set<String> = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func isRead(packageId: String, link: String) -> Bool {
        let key = BookIdUtils.make(extensionPackageId: packageId, detailUrl: link)
        guard !key.isEmpty else { return false }
        lock.lock()
        defer { lock.unlock() }
        loadIfNeeded()
        return set.contains(key)
    }

    func markRead(packageId: String, link: String) {
        let key = BookIdUtils.make(extensionPackageId: packageId, detailUrl: link)
        guard !key.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        loadIfNeeded()
        var list = order ?? []
        list.removeAll { $0 == key }
        list.append(key)
        if list.count > Self.maxEntries { list.removeFirst(list.count - Self.maxEntries) }
        order = list
        set = Set(list)
        defaults.set(list, forKey: Self.defaultsKey)
    }

    private func loadIfNeeded() {
        guard order == nil else { return }
        let stored = defaults.stringArray(forKey: Self.defaultsKey) ?? []
        order = stored
        set = Set(stored)
    }
}
