import Foundation

/// Số liệu đọc / nghe của **một tháng** = một file `reading_stats/<yyyy-MM>.json` (`ReadingStatsStore`).
struct ReadingStatsMonth: Codable, Sendable {
    /// Giây đọc và giây nghe của một truyện trong một ngày.
    struct Entry: Codable, Sendable {
        var read = 0
        var listen = 0

        var total: Int { read + listen }
    }

    /// Chữ và bìa chép lúc đếm: truyện xoá khỏi thư viện rồi vẫn hiện được tên.
    struct BookInfo: Codable, Sendable, Equatable {
        var title: String
        var coverUrl: String
        var packageId: String
    }

    /// Khoá của truyện thuộc tiện ích không lưu lịch sử: chỉ cộng giờ, không ghi truyện nào.
    static let privateBookKey = ""

    /// `yyyy-MM-dd` → `bookId` → số giây.
    var days: [String: [String: Entry]] = [:]
    var books: [String: BookInfo] = [:]

    mutating func add(day: String, bookId: String, read: Int, listen: Int) {
        var entry = days[day]?[bookId] ?? Entry()
        entry.read += read
        entry.listen += listen
        days[day, default: [:]][bookId] = entry
    }

    /// Gộp bản khôi phục: mỗi ô lấy số lớn hơn, nên khôi phục nhiều lần vẫn ra một kết quả.
    func merging(_ other: ReadingStatsMonth) -> ReadingStatsMonth {
        var result = self
        for (day, entries) in other.days {
            for (bookId, incoming) in entries {
                var entry = result.days[day]?[bookId] ?? Entry()
                entry.read = max(entry.read, incoming.read)
                entry.listen = max(entry.listen, incoming.listen)
                result.days[day, default: [:]][bookId] = entry
            }
        }
        result.books.merge(other.books) { current, _ in current }
        return result
    }

    /// Đổi nguồn: dồn số liệu của truyện cũ sang truyện mới.
    mutating func rename(from oldBookId: String, to newBookId: String) -> Bool {
        var changed = false
        for (day, entries) in days {
            guard let old = entries[oldBookId] else { continue }
            days[day]?[oldBookId] = nil
            add(day: day, bookId: newBookId, read: old.read, listen: old.listen)
            changed = true
        }
        if let info = books.removeValue(forKey: oldBookId) {
            if books[newBookId] == nil { books[newBookId] = info }
            changed = true
        }
        return changed
    }
}
