import Foundation

/// Số liệu đã gộp của một kỳ cho màn Thống kê. Tính thuần từ các tháng đã nạp, chạy được ngoài main.
struct ReadingStatsSummary: Sendable {
    enum Period: String, CaseIterable, Identifiable, Sendable {
        case week, month, year, all

        var id: String { rawValue }

        var title: String {
            switch self {
            case .week: return "Tuần"
            case .month: return "Tháng"
            case .year: return "Năm"
            case .all: return "Tất cả"
            }
        }

        /// "tuần này", "tất cả": dùng ở ô tổng và tiêu đề danh sách truyện.
        var phrase: String {
            switch self {
            case .week: return "tuần này"
            case .month: return "tháng này"
            case .year: return "năm nay"
            case .all: return "từ trước tới nay"
            }
        }
    }

    struct Bar: Identifiable, Sendable {
        let label: String
        var read = 0
        var listen = 0

        var id: String { label }
    }

    struct BookTotal: Identifiable, Sendable {
        let bookId: String
        let info: ReadingStatsMonth.BookInfo
        let seconds: Int

        var id: String { bookId }
    }

    var read = 0
    var listen = 0
    var streakDays = 0
    var bars: [Bar] = []
    /// Nhiều nhất trước. Không có truyện của tiện ích không lưu lịch sử.
    var books: [BookTotal] = []

    var total: Int { read + listen }

    /// Một ngày phải có ít nhất chừng này giây mới tính vào chuỗi ngày.
    private static let streakMinimumSeconds = 60

    static func make(period: Period, months: [String: ReadingStatsMonth], now: Date = Date()) -> ReadingStatsSummary {
        var summary = ReadingStatsSummary()
        var dayTotals: [String: ReadingStatsMonth.Entry] = [:]
        for month in months.values {
            for (day, entries) in month.days {
                var total = dayTotals[day] ?? ReadingStatsMonth.Entry()
                for entry in entries.values {
                    total.read += entry.read
                    total.listen += entry.listen
                }
                dayTotals[day] = total
            }
        }
        summary.streakDays = streak(dayTotals, now: now)

        let slots = Self.slots(period: period, dayTotals: dayTotals, now: now)
        summary.bars = slots.map { slot in
            var bar = Bar(label: slot.label)
            for (day, total) in dayTotals where day.hasPrefix(slot.prefix) {
                bar.read += total.read
                bar.listen += total.listen
            }
            return bar
        }
        summary.read = summary.bars.reduce(0) { $0 + $1.read }
        summary.listen = summary.bars.reduce(0) { $0 + $1.listen }

        var bookSeconds: [String: Int] = [:]
        var infos: [String: ReadingStatsMonth.BookInfo] = [:]
        for (_, month) in months.sorted(by: { $0.key < $1.key }) {
            infos.merge(month.books) { _, newer in newer }
            for (day, entries) in month.days where slots.contains(where: { day.hasPrefix($0.prefix) }) {
                for (bookId, entry) in entries { bookSeconds[bookId, default: 0] += entry.total }
            }
        }
        summary.books = bookSeconds.compactMap { bookId, seconds in
            guard bookId != ReadingStatsMonth.privateBookKey, let info = infos[bookId] else { return nil }
            return BookTotal(bookId: bookId, info: info, seconds: seconds)
        }
        .sorted { ($0.seconds, $1.bookId) > ($1.seconds, $0.bookId) }
        return summary
    }

    /// `yyyy-MM-dd` theo lịch dương và múi giờ của máy.
    static func dayKey(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    // MARK: - Nội bộ

    /// Tuần bắt đầu từ thứ Hai.
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        calendar.firstWeekday = 2
        return calendar
    }

    /// Một cột: nhãn + tiền tố của khoá ngày (`yyyy-MM-dd`, `yyyy-MM` hoặc `yyyy`).
    private typealias Slot = (label: String, prefix: String)

    private static func slots(period: Period, dayTotals: [String: ReadingStatsMonth.Entry], now: Date) -> [Slot] {
        let calendar = Self.calendar
        let today = dayKey(now)
        switch period {
        case .week:
            let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            return ["T2", "T3", "T4", "T5", "T6", "T7", "CN"].enumerated().map { offset, label in
                (label, dayKey(calendar.date(byAdding: .day, value: offset, to: start) ?? start))
            }
        case .month:
            let count = calendar.range(of: .day, in: .month, for: now)?.count ?? 31
            return (1...count).map { ("\($0)", String(today.prefix(8)) + String(format: "%02d", $0)) }
        case .year:
            return (1...12).map { ("Th\($0)", String(today.prefix(5)) + String(format: "%02d", $0)) }
        case .all:
            return allTimeSlots(firstDay: dayTotals.keys.min() ?? today, today: today)
        }
    }

    /// Tới hai năm thì mỗi cột một tháng, lâu hơn thì mỗi cột một năm.
    private static func allTimeSlots(firstDay: String, today: String) -> [Slot] {
        let first = monthNumber(firstDay)
        let last = max(monthNumber(today), first)
        if last - first < 24 {
            return (first...last).map { value in
                let year = value / 12, month = value % 12 + 1
                return ("\(month)/\(year % 100)", String(format: "%04d-%02d", year, month))
            }
        }
        return (first / 12...last / 12).map { ("\($0)", String(format: "%04d", $0)) }
    }

    private static func monthNumber(_ day: String) -> Int {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count >= 2 else { return 0 }
        return parts[0] * 12 + parts[1] - 1
    }

    /// Số ngày liên tục tới hôm nay. Hôm nay chưa đọc thì tính tới hôm qua, chưa coi là đứt chuỗi.
    private static func streak(_ totals: [String: ReadingStatsMonth.Entry], now: Date) -> Int {
        let calendar = Self.calendar
        func counts(_ date: Date) -> Bool { (totals[dayKey(date)]?.total ?? 0) >= streakMinimumSeconds }
        func previous(_ date: Date) -> Date { calendar.date(byAdding: .day, value: -1, to: date) ?? .distantPast }

        var date = counts(now) ? now : previous(now)
        var days = 0
        while counts(date) {
            days += 1
            date = previous(date)
        }
        return days
    }
}
