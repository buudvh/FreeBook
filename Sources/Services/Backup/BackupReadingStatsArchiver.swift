import Foundation

/// Sao lưu / khôi phục số liệu đọc và nghe (`reading_stats/` ⇄ entry `library/reading_stats.json` = `[yyyy-MM: tháng]`).
///
/// Đi kèm nhóm `.books`, không có `BackupScope` riêng (cùng lý do `BackupAnnotationArchiver`). Khôi phục là gộp: mỗi ô lấy
/// số lớn hơn (`ReadingStatsMonth.merging`). Archive cũ không có entry ⇒ bỏ qua.
enum BackupReadingStatsArchiver {
    static func stage(into staging: URL) {
        let months = ReadingStatsStore.loadAll()
        guard !months.isEmpty else { return }
        do {
            try BackupZipArchive.stage(
                data: JSONEncoder().encode(months), entryName: BackupPaths.readingStats, in: staging
            )
            AppLogger.shared.log("💾 [Backup] Đã sao lưu thống kê đọc / nghe của \(months.count) tháng")
        } catch {
            AppLogger.shared.log("❌ [Backup] Không sao lưu được thống kê đọc / nghe: \(error.localizedDescription)")
        }
    }

    static func restore(from directory: URL) -> [String] {
        guard let data = BackupZipArchive.readStaged(entryName: BackupPaths.readingStats, in: directory) else { return [] }
        do {
            let merged = ReadingStatsStore.mergeRestored(try JSONDecoder().decode([String: ReadingStatsMonth].self, from: data))
            AppLogger.shared.log("♻️ [Restore] Thống kê đọc / nghe: gộp \(merged) tháng")
            return []
        } catch {
            AppLogger.shared.log("❌ [Restore] Không đọc được thống kê đọc / nghe trong bản sao lưu: \(error.localizedDescription)")
            return ["Thống kê đọc / nghe: không đọc được dữ liệu trong bản sao lưu"]
        }
    }
}
