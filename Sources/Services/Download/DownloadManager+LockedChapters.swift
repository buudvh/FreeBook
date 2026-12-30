import Foundation

/// Tải cả truyện bỏ qua chương đang khoá: nhiều tiện ích trả câu báo "chương VIP" như nội dung thật, tải về là lưu câu báo đó.
extension DownloadManager {
    /// Bỏ chương khoá chưa có trên máy. Gọi **trước** khi áp `limit` để giới hạn N chương ra đúng N chương tải được.
    internal static func skippingLockedChapters(
        _ chapters: [StoredChapterSnapshot],
        bookId: String
    ) throws -> [StoredChapterSnapshot] {
        let downloadable = chapters.filter { $0.access != .locked || $0.isCached }
        let skipped = chapters.count - downloadable.count
        guard skipped > 0 else { return chapters }
        AppLogger.shared.log("[DownloadManager] Bỏ qua \(skipped) chương đang khoá | bookHash=\(String(Chapter.hashUrl(bookId).prefix(8)))")
        guard !downloadable.isEmpty else {
            throw NSError(domain: "DownloadManager", code: -4, userInfo: [NSLocalizedDescriptionKey: "Các chương cần tải đều đang khoá."])
        }
        return downloadable
    }
}
