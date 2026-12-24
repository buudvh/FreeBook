import Foundation

/// Thay file bìa `covers/<sha>.jpg` của một truyện từ popup "Đổi ảnh bìa" (`BookCoverChangePopup`). Bìa cũ chỉ bị ghi đè khi
/// đã có ảnh mới đọc được: URL sai / mất mạng thì bìa đang có vẫn nguyên.
enum BookCoverReplacer {
    enum Failure: LocalizedError {
        case download
        case write

        var errorDescription: String? {
            switch self {
            case .download: return "Không tải được ảnh từ URL này."
            case .write: return "Ảnh không đọc được hoặc không lưu được."
            }
        }
    }

    /// Ghi ảnh chọn từ máy.
    static func replace(bookId: String, data: Data) async throws {
        let saved = await Task.detached(priority: .userInitiated) {
            ImageCacheManager.shared.saveCover(data: data, for: bookId) != nil
        }.value
        guard saved else { throw Failure.write }
    }

    /// Tải ảnh ở `url` (kèm `Referer` của nguồn) rồi ghi.
    static func replace(bookId: String, url: String, host: String?, packageId: String) async throws {
        let absolute = CoverRequestResolver.displayURL(url, itemHost: host, packageId: packageId)
        let referer = CoverRequestResolver.referer(itemHost: host, packageId: packageId)
        // Kho byte tạm khoá theo `bookId` ⇒ ghép URL + mã lượt để không nhận lại ảnh của URL trước.
        let requestKey = "\(bookId)|\(absolute)|\(UUID().uuidString)"
        let data: Data? = await withCheckedContinuation { continuation in
            ImageCacheManager.shared.fetchTransientCoverData(
                urlStr: absolute, bookId: requestKey, referer: referer, packageId: packageId
            ) { data in
                continuation.resume(returning: data)
            }
        }
        guard let data else { throw Failure.download }
        try await replace(bookId: bookId, data: data)
    }
}
