import Foundation

/// Engine lưu trữ mức thấp, chủ **duy nhất** của `applicationSupportDirectory/reading_stats/`: mỗi tháng một file
/// `<yyyy-MM>.json` (`ReadingStatsMonth`). Đọc / ghi đồng bộ, tuần tự qua `lock`, gọi được từ luồng bất kỳ.
///
/// Xoá truyện **không** xoá số liệu của nó (giờ đã đọc vẫn là giờ đã đọc). Đổi nguồn ⇒ `rename`. Sao lưu ⇒
/// `BackupReadingStatsArchiver`.
enum ReadingStatsStore {
    static let directoryName = "reading_stats"

    private static let lock = NSLock()

    private static var directoryURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(directoryName, isDirectory: true)
    }

    /// Cộng thêm một đợt đếm (`ReadingStatsTracker` gom ~1 phút một lần).
    static func add(_ batch: ReadingStatsMonth) {
        guard !batch.days.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        for (month, days) in Dictionary(grouping: batch.days, by: { String($0.key.prefix(7)) }) {
            guard var stored = loadForWriting(month) else { continue }
            for (day, entries) in days {
                for (bookId, entry) in entries {
                    stored.add(day: day, bookId: bookId, read: entry.read, listen: entry.listen)
                    if let info = batch.books[bookId] { stored.books[bookId] = info }
                }
            }
            save(stored, month: month)
        }
    }

    /// Mọi tháng trên máy, khoá = `yyyy-MM`.
    static func loadAll() -> [String: ReadingStatsMonth] {
        lock.lock()
        defer { lock.unlock() }
        return loadAllLocked()
    }

    static func rename(from oldBookId: String, to newBookId: String) {
        guard !oldBookId.isEmpty, !newBookId.isEmpty, oldBookId != newBookId else { return }
        lock.lock()
        defer { lock.unlock() }
        for (month, stored) in loadAllLocked() {
            var value = stored
            if value.rename(from: oldBookId, to: newBookId) { save(value, month: month) }
        }
    }

    /// Khôi phục: gộp từng tháng vào bản trên máy. Trả số tháng đã gộp.
    static func mergeRestored(_ months: [String: ReadingStatsMonth]) -> Int {
        lock.lock()
        defer { lock.unlock() }
        var merged = 0
        for (month, incoming) in months where isMonthKey(month) {
            guard let stored = loadForWriting(month) else { continue }
            save(stored.merging(incoming), month: month)
            merged += 1
        }
        return merged
    }

    // MARK: - Nội bộ (gọi khi đã giữ `lock`)

    private static func fileURL(_ month: String) -> URL {
        directoryURL.appendingPathComponent("\(month).json")
    }

    /// `yyyy-MM`: khoá đến từ bản sao lưu được ghép thành tên file nên phải kiểm.
    private static func isMonthKey(_ value: String) -> Bool {
        let parts = value.split(separator: "-", omittingEmptySubsequences: false)
        return parts.count == 2 && parts[0].count == 4 && parts[1].count == 2
            && parts.allSatisfy { $0.utf8.allSatisfy { (48...57).contains($0) } }
    }

    private static func loadAllLocked() -> [String: ReadingStatsMonth] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directoryURL, includingPropertiesForKeys: nil)) ?? []
        var result: [String: ReadingStatsMonth] = [:]
        for url in files where url.pathExtension == "json" {
            let month = url.deletingPathExtension().lastPathComponent
            guard isMonthKey(month), let data = try? Data(contentsOf: url),
                  let value = try? JSONDecoder().decode(ReadingStatsMonth.self, from: data) else { continue }
            result[month] = value
        }
        return result
    }

    /// Chưa có file ⇒ bản rỗng. File hỏng ⇒ cất sang `.broken` rồi trả bản rỗng. Không đọc được (máy đang khoá…) ⇒ `nil`,
    /// nơi gọi bỏ lượt ghi để không đè mất số liệu cũ.
    private static func loadForWriting(_ month: String) -> ReadingStatsMonth? {
        let url = fileURL(month)
        guard FileManager.default.fileExists(atPath: url.path) else { return ReadingStatsMonth() }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            AppLogger.shared.log("❌ [ReadingStats] Không đọc được số liệu tháng \(month): \(error.localizedDescription)")
            return nil
        }
        if let value = try? JSONDecoder().decode(ReadingStatsMonth.self, from: data) { return value }
        AppLogger.shared.log("❌ [ReadingStats] File số liệu tháng \(month) hỏng, cất sang bản .broken")
        let stamp = Int(Date().timeIntervalSince1970)
        try? FileManager.default.moveItem(at: url, to: directoryURL.appendingPathComponent("\(month).broken-\(stamp)"))
        return ReadingStatsMonth()
    }

    private static func save(_ value: ReadingStatsMonth, month: String) {
        do {
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            try JSONEncoder().encode(value).write(to: fileURL(month), options: .atomic)
        } catch {
            AppLogger.shared.log("❌ [ReadingStats] Không ghi được số liệu tháng \(month): \(error.localizedDescription)")
        }
    }
}
