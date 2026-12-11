import Foundation

/// Các trang **đã biết** của một chủ đề diễn đàn đã mở (plan `2026-12-10-plan-forum-news-extension.md` bước 13): token
/// trang của `posts.js` theo thứ tự (`tokens[0]` = `""` = trang 1; token sau là `data2` lượt trước trả — có thể là số trang
/// "2" hay con trỏ mờ như Weibo) + `total_pages` nếu script khai. Có chúng thì mở lại chủ đề ở trang N gọi thẳng
/// `posts(url, tokens[N-1])`, kể cả khi script không có số trang.
///
/// `UserDefaults` khoá `forumThreadPages` = `[bookId: JSON]` (chữ đầu thường ⇒ Backup tự gói). Có lock + cache theo bản
/// đã đọc. Đi theo truyện: xoá truyện (`BookStorageManager.deleteBookSideData`), đổi nguồn (`BookSourceMigrator`).
final class ForumThreadPageStore: @unchecked Sendable {
    struct Pages: Codable, Equatable, Sendable {
        /// Token của trang 1, 2, … (đã biết). Luôn có ít nhất trang 1 (`""`).
        var tokens: [String]
        /// `total_pages` script khai gần nhất; `nil` = không có số trang (chỉ đi tới trang kế).
        var totalPages: Int?
        /// Token của trang sau trang cuối đã biết (`data2` lượt gần nhất); `nil` = hết.
        var nextToken: String?

        static let firstPage = Pages(tokens: [""], totalPages: nil, nextToken: nil)

        /// Token mở trang `index`: đã biết ⇒ token đó; ngay sau trang cuối đã biết ⇒ `nextToken`; có `total_pages` ⇒
        /// `"<index+1>"` (hợp đồng: có tổng thì nhảy trang được bằng số trang); không ⇒ `nil`. Dùng chung cho phiên đọc
        /// (`ForumThreadSession`) và nguồn TTS (`ForumNewsTTSProvider`, 1.3.1291).
        func token(for index: Int) -> String? {
            guard index >= 0 else { return nil }
            if index < tokens.count { return tokens[index] }
            if index == tokens.count, let nextToken { return nextToken }
            if let totalPages, index < totalPages { return String(index + 1) }
            return nil
        }

        /// Bản sau khi trang `index` (mở bằng `token`) tải xong: ghi token + tổng trang + token trang sau.
        func remembering(page: ForumPostsPage, index: Int, token: String) -> Pages {
            var updated = self
            if index < updated.tokens.count {
                updated.tokens[index] = token
            } else {
                // Nhảy bằng số trang (có tổng) có thể bỏ cách trang ⇒ lấp chỗ trống bằng số trang.
                while updated.tokens.count < index { updated.tokens.append(String(updated.tokens.count + 1)) }
                updated.tokens.append(token)
            }
            if let total = page.totalPages { updated.totalPages = total }
            if index == updated.tokens.count - 1 {
                updated.nextToken = page.next
            } else if let next = page.next, index + 1 < updated.tokens.count, updated.tokens[index + 1] != next {
                // Token trang sau đổi (con trỏ mới) ⇒ các trang biết sau đó không còn tin được.
                updated.tokens = Array(updated.tokens.prefix(index + 1))
                updated.nextToken = next
            }
            return updated
        }
    }

    static let shared = ForumThreadPageStore()
    static let defaultsKey = "forumThreadPages"
    /// Trần số trang nhớ cho một chủ đề (chủ đề vài nghìn trang vẫn nhớ đủ cho "Về trang đang đọc").
    private static let maxTokens = 5000

    private let lock = NSLock()
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func pages(bookId: String) -> Pages? {
        guard !bookId.isEmpty else { return nil }
        lock.lock()
        defer { lock.unlock() }
        guard let data = loadLocked()[bookId] else { return nil }
        return try? JSONDecoder().decode(Pages.self, from: data)
    }

    func save(_ pages: Pages, bookId: String) {
        guard !bookId.isEmpty, let data = try? JSONEncoder().encode(Self.trimmed(pages)) else { return }
        lock.lock()
        defer { lock.unlock() }
        var table = loadLocked()
        guard table[bookId] != data else { return }
        table[bookId] = data
        defaults.set(table, forKey: Self.defaultsKey)
    }

    func remove(bookId: String) {
        lock.lock()
        defer { lock.unlock() }
        var table = loadLocked()
        guard table.removeValue(forKey: bookId) != nil else { return }
        if table.isEmpty {
            defaults.removeObject(forKey: Self.defaultsKey)
        } else {
            defaults.set(table, forKey: Self.defaultsKey)
        }
    }

    private func loadLocked() -> [String: Data] {
        defaults.dictionary(forKey: Self.defaultsKey) as? [String: Data] ?? [:]
    }

    private static func trimmed(_ pages: Pages) -> Pages {
        guard pages.tokens.count > maxTokens else { return pages }
        var copy = pages
        copy.tokens = Array(pages.tokens.prefix(maxTokens))
        return copy
    }
}
