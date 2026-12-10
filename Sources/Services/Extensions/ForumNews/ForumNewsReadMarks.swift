import Foundation
import Observation

/// Dấu "đã đọc" của chủ đề / bài báo trong danh sách (mockup F1 / F2: hàng đã mở hiện mờ, ghi "đã đọc"). Nhớ theo
/// (tiện ích, link) — `BookIdUtils.make` — trong `UserDefaults` `forumNewsReadMarks` (mảng, mới nhất cuối, trần
/// `maxEntries`). Có lock + cache; danh sách đọc trong `body` nên tra phải rẻ (Set trong RAM).
///
/// Kho không tự phát thay đổi ⇒ hàng đọc thêm `Revision.shared.value` (tăng khi một mục **mới** được đánh dấu) để vẽ lại
/// ngay khi quay về từ màn đọc (1.3.1271, anh Bửu: "sửa luôn dấu đã đọc không tự cập nhật").
final class ForumNewsReadMarks: @unchecked Sendable {
    /// Mốc "có mục mới được đánh dấu đã đọc" cho các hàng danh sách đọc trong `body`.
    @MainActor
    @Observable
    final class Revision {
        static let shared = Revision()
        private(set) var value = 0

        private init() {}

        func bump() { value &+= 1 }
    }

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
        let isNew = !set.contains(key)
        var list = order ?? []
        list.removeAll { $0 == key }
        list.append(key)
        if list.count > Self.maxEntries { list.removeFirst(list.count - Self.maxEntries) }
        order = list
        set = Set(list)
        defaults.set(list, forKey: Self.defaultsKey)
        // Chỉ mục mới đổi chữ "đã đọc" của hàng (đọc lại mục cũ chỉ dời thứ tự trong kho).
        if isNew { Task { @MainActor in Revision.shared.bump() } }
    }

    private func loadIfNeeded() {
        guard order == nil else { return }
        let stored = defaults.stringArray(forKey: Self.defaultsKey) ?? []
        order = stored
        set = Set(stored)
    }
}
