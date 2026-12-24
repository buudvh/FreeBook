import Foundation

public final class BookDetailCacheManager {
    public static let shared = BookDetailCacheManager()
    
    private var cache: [String: BookDetailCacheEntry] = [:]
    private let cacheTimeout: TimeInterval = 300 // 5 phút
    private let queue = DispatchQueue(label: "BookDetailCacheManager.queue", attributes: .concurrent)
    
    private init() {}
    
    public struct BookDetailCacheEntry {
        let title: String
        let author: String
        let coverUrl: String
        let desc: String
        let detail: String
        let genres: [CategoryResult]
        let suggests: [CategoryResult]
        let comments: [CategoryResult]
        let host: String
        let timestamp: Date
    }
    
    public func getCache(for bookId: String) -> BookDetailCacheEntry? {
        return queue.sync {
            guard let entry = cache[bookId] else { return nil }
            if Date().timeIntervalSince(entry.timestamp) > cacheTimeout {
                cache.removeValue(forKey: bookId)
                return nil
            }
            return entry
        }
    }
    
    /// Trường người dùng tự sửa thay cho giá trị của nguồn (`BookInfoEditStore`) ⇒ nơi đọc bản nhớ không thấy lại tên cũ.
    public func setCache(for bookId: String, entry: BookDetailCacheEntry) {
        let info = BookInfoEditStore.shared.resolve(
            bookId: bookId, title: entry.title, author: entry.author, coverUrl: entry.coverUrl
        )
        queue.async(flags: .barrier) {
            self.cache[bookId] = entry
        }
        updateInfo(for: bookId, title: info.title, author: info.author, coverUrl: info.coverUrl)
    }
    
    /// Người dùng vừa sửa tên / tác giả / bìa ⇒ thay ba trường đó trong bản nhớ (nếu có), giữ nguyên hạn dùng.
    public func updateInfo(for bookId: String, title: String, author: String, coverUrl: String) {
        queue.async(flags: .barrier) {
            guard let entry = self.cache[bookId] else { return }
            self.cache[bookId] = BookDetailCacheEntry(
                title: title, author: author, coverUrl: coverUrl, desc: entry.desc, detail: entry.detail,
                genres: entry.genres, suggests: entry.suggests, comments: entry.comments, host: entry.host,
                timestamp: entry.timestamp
            )
        }
    }

    public func clearCache(for bookId: String) {
        queue.async(flags: .barrier) {
            self.cache.removeValue(forKey: bookId)
        }
    }
    
    public func clearAllCache() {
        queue.async(flags: .barrier) {
            self.cache.removeAll()
        }
    }
}