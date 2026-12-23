import Foundation

/// Kết quả của **một** truyện trong lượt chuyển truyện mất nguồn (1.3.1413, anh Bửu: toast chung không cho biết truyện nào
/// được, truyện nào lỗi) — `MissingSourceRebindCoordinator.results`, hiện ở trang "Kết quả chuyển nguồn" của sheet hub.
struct MissingSourceRebindResult: Identifiable, Equatable, Codable, Sendable {
    enum Status: Equatable, Codable, Sendable {
        /// Đã đọc lại từ kho dữ liệu: truyện ở nguồn mới, bản cũ (nếu đi luồng Đổi nguồn) đã xoá. `unreadableChapters`:
        /// chương đã tải mà file hỏng / mất nên không chép được — tải lại ở nguồn mới khi đọc.
        case switched(unreadableChapters: Int)
        /// Đã có bản ở nguồn mới nhưng bản cũ còn đó: `failedChapters` chương ghi lỗi, hoặc 0 = chưa xoá được bản cũ.
        case keptOldBook(failedChapters: Int)
        case incompatible
        case failed(message: String)
        /// Màn của truyện đang mở (chỉ lượt chạy tay) — truyện về lại `pending`.
        case bookOpen
    }

    /// `notification_inbox/source_rebind.json` (`NotificationInboxStateFile`): danh sách còn nguyên sau khi mở lại app, như
    /// mọi dòng của màn Thông báo (1.3.1412), tới khi bấm ×.
    struct SavedState: Codable {
        var results: [MissingSourceRebindResult] = []
        var hasUnseenFailure = false
        /// `bookId` cũ → `failureKind` đã báo bằng toast.
        var reportedFailures: [String: String] = [:]
    }

    let oldBookId: String
    /// Truyện còn lại sau lượt: `oldBookId` khi gắn lại tại chỗ / không chuyển được, truyện mới khi đi luồng Đổi nguồn.
    let bookId: String
    let title: String
    /// Tiện ích của `bookId` sau lượt (tên truyện dịch theo cấu hình của nguồn đó).
    let packageId: String
    /// Tên tiện ích đích, rỗng khi không chuyển được.
    let extName: String
    let status: Status

    var id: String { oldBookId }

    var isSwitched: Bool {
        if case .switched = status { return true }
        return false
    }

    /// Loại lỗi, không kèm nội dung lỗi — để nhớ "đã báo lỗi này của truyện này" qua các lần mở app. `nil` = đã chuyển.
    var failureKind: String? {
        switch status {
        case .switched: return nil
        case .keptOldBook: return "keptOldBook"
        case .incompatible: return "incompatible"
        case .failed: return "failed"
        case .bookOpen: return "bookOpen"
        }
    }

    var detail: String {
        switch status {
        case .switched(let unreadable):
            let base = "Đã chuyển sang \(extName)"
            return unreadable > 0 ? "\(base), \(unreadable) chương tải hỏng sẽ tải lại khi đọc" : base
        case .keptOldBook(let failed):
            let reason = failed > 0 ? "vì \(failed) chương chép lỗi" : "vì chưa xoá được"
            return "Đã thêm bản ở \(extName), bản cũ còn giữ \(reason)"
        case .incompatible:
            return "Mục lục nguồn mới khác hẳn, hãy dùng Đổi nguồn"
        case .failed(let message):
            // Lỗi của script tiện ích có thể rất dài; bản đầy đủ có trong log (`❌ [SourceRebind]`).
            let short = message.count > 120 ? String(message.prefix(120)) + "…" : message
            return "Lỗi: \(short)"
        case .bookOpen:
            return "Đang mở, đóng màn đó rồi bấm Chuyển lại"
        }
    }
}
