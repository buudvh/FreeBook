import Foundation

/// Giờ của item / bài / bài báo diễn đàn – tin tức (hợp đồng vbook: `time` là **chữ hiển thị** "2 hours ago" /
/// "12/03/2025 10:30", **hoặc** epoch giây / mili giây ⇒ định dạng theo máy). Thuần, gọi được ở mọi luồng.
enum ForumNewsTimeFormatter {
    /// Epoch từ năm 2001 trở đi (giây ≥ 1e9; mili giây ≥ 1e12) — số nhỏ hơn coi như chữ (vd "2024").
    private static let minimumSeconds: Double = 1_000_000_000
    private static let millisecondThreshold: Double = 100_000_000_000

    private static let sameYearFormatter = makeFormatter("dd/MM HH:mm")
    private static let otherYearFormatter = makeFormatter("dd/MM/yyyy HH:mm")
    private static let lock = NSLock()

    /// Chữ hiển thị: chữ của script giữ nguyên (đã trim); epoch ⇒ "dd/MM HH:mm" (khác năm ⇒ thêm năm).
    static func display(_ raw: String, now: Date = Date()) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let date = date(fromEpoch: trimmed) else { return trimmed }
        let calendar = Calendar(identifier: .gregorian)
        let formatter = calendar.component(.year, from: date) == calendar.component(.year, from: now)
            ? sameYearFormatter : otherYearFormatter
        lock.lock()
        defer { lock.unlock() }
        return formatter.string(from: date)
    }

    /// `raw` toàn chữ số (có thể có phần thập phân) và đủ lớn ⇒ ngày giờ; không thì `nil`.
    static func date(fromEpoch raw: String) -> Date? {
        guard !raw.isEmpty, raw.allSatisfy({ $0.isNumber || $0 == "." }), let value = Double(raw),
              value >= minimumSeconds else { return nil }
        let seconds = value >= millisecondThreshold ? value / 1000 : value
        return Date(timeIntervalSince1970: seconds)
    }

    private static func makeFormatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.dateFormat = format
        return formatter
    }
}
