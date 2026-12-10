import Foundation

/// Engine lưu trữ mức thấp — chủ **duy nhất** của thư mục `applicationSupportDirectory/name_source_results/` ("Name từ tiện
/// ích", plan `2026-12-10-plan-name-extension.md`): mỗi truyện một file `<sha256(bookId)>.json` = **một** `NameSourceRun`
/// (lần lấy gần nhất; lấy lần mới ⇒ đè). Không giữ trạng thái; đọc / ghi đồng bộ, gọi được từ luồng bất kỳ (tuần tự qua
/// `lock`). Khuôn `LocalNameFilterHistoryStore`.
///
/// Đi theo truyện: đổi nguồn (`BookSourceMigrator` chép — đích đã có thì giữ — / xoá), xoá truyện
/// (`BookStorageManager.deleteBookSideData`), Dung lượng (chung hàng `StorageUsageCategory.nameFilterDrafts`), Dọn rác (file
/// của truyện không còn trong thư viện, `JunkScanner.deletedBookCandidates`). Sao lưu **không** gói. Ghi `.atomic`; file đọc
/// lỗi ⇒ đổi tên sang `.broken-<thời điểm>.json` rồi coi như chưa có.
enum NameSourceResultStore {
    static let directoryName = "name_source_results"

    /// Nội dung một file (có `version` để đổi định dạng sau này).
    private struct FileContent: Codable {
        var version: Int = 1
        var run: NameSourceRun
    }

    private static let lock = NSLock()

    static var directoryURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent(directoryName, isDirectory: true)
    }

    /// Tên file = SHA-256 hex của `bookId` (cùng hàm băm của gói tạm / Lịch sử lọc / `JunkScanner`).
    static func fileURL(bookId: String) -> URL {
        directoryURL.appendingPathComponent("\(bookId.sha256()).json")
    }

    // MARK: - Đọc / ghi

    static func load(bookId: String) -> NameSourceRun? {
        guard !bookId.isEmpty else { return nil }
        lock.lock()
        defer { lock.unlock() }
        return loadLocked(bookId: bookId)
    }

    static func save(_ run: NameSourceRun, bookId: String) {
        guard !bookId.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        saveLocked(run, bookId: bookId)
    }

    /// Đổi nguồn: chép lần lấy của truyện cũ sang truyện đích **khi đích chưa có**. Không xoá bản cũ; chạy lại nhiều lần
    /// cho cùng kết quả.
    static func copy(from oldBookId: String, to newBookId: String) {
        guard !oldBookId.isEmpty, !newBookId.isEmpty, oldBookId != newBookId else { return }
        lock.lock()
        defer { lock.unlock() }
        guard let source = loadLocked(bookId: oldBookId), loadLocked(bookId: newBookId) == nil else { return }
        saveLocked(source, bookId: newBookId)
        AppLogger.shared.log("🧩 [NameSource] Chép lần lấy name sang truyện mới (\(source.packs.count) bộ)")
    }

    /// Xoá lần lấy của một truyện (xoá truyện, đổi nguồn xong / lùi lại). Trả `false` khi file còn mà xoá lỗi.
    @discardableResult
    static func delete(bookId: String) -> Bool {
        guard !bookId.isEmpty else { return true }
        lock.lock()
        defer { lock.unlock() }
        let url = fileURL(bookId: bookId)
        removeQuarantined(of: url)
        guard FileManager.default.fileExists(atPath: url.path) else { return true }
        do {
            try FileManager.default.removeItem(at: url)
            return true
        } catch {
            AppLogger.shared.log("❌ [NameSource] Không xoá được lần lấy name của truyện: \(error.localizedDescription)")
            return false
        }
    }

    // MARK: - Nội bộ (gọi khi đã giữ `lock`)

    private static func loadLocked(bookId: String) -> NameSourceRun? {
        let url = fileURL(bookId: bookId)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(FileContent.self, from: Data(contentsOf: url)).run
        } catch {
            AppLogger.shared.log("❌ [NameSource] File lần lấy name hỏng, cất sang bản .broken: \(error.localizedDescription)")
            quarantine(url)
            return nil
        }
    }

    private static func saveLocked(_ run: NameSourceRun, bookId: String) {
        let url = fileURL(bookId: bookId)
        do {
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(FileContent(run: run)).write(to: url, options: .atomic)
        } catch {
            AppLogger.shared.log("❌ [NameSource] Không ghi được lần lấy name: \(error.localizedDescription)")
        }
    }

    private static func quarantine(_ url: URL) {
        let stamp = Int(Date().timeIntervalSince1970)
        let target = url.deletingPathExtension().appendingPathExtension("broken-\(stamp).json")
        try? FileManager.default.moveItem(at: url, to: target)
    }

    /// Bản `.broken-…` đã cất của một truyện: xoá theo truyện (Dọn rác bỏ qua tên không phải 64 ký tự hex).
    private static func removeQuarantined(of url: URL) {
        let prefix = url.deletingPathExtension().lastPathComponent + ".broken-"
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directoryURL.path)) ?? []
        for name in names where name.hasPrefix(prefix) && name.hasSuffix(".json") {
            try? FileManager.default.removeItem(at: directoryURL.appendingPathComponent(name))
        }
    }
}
