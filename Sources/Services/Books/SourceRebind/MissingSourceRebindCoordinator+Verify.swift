import Foundation
import SwiftData

/// Kiểm lại với kho dữ liệu sau khi chuyển (1.3.1413, anh Bửu: báo "thành công" mà truyện vẫn ở nguồn cũ). Trước đó lượt
/// báo "Đã chuyển" ngay ở mốc chốt của luồng Đổi nguồn, trong khi bản cũ có thể được giữ (chép chương lỗi) hoặc xoá lỗi.
extension MissingSourceRebindCoordinator {
    /// Chờ tối đa chừng này cho bước dọn bản cũ (~1,2 s sau mốc chốt, lâu hơn khi TTS đang chuyển phiên).
    private static let cleanupPollNanoseconds: UInt64 = 250_000_000
    private static let cleanupPollLimit = 120

    /// Luồng Đổi nguồn: chỉ `.switched` khi bản mới nằm đúng nguồn mới **và** bản cũ đã xoá.
    func verifiedStatus(
        of outcome: BookSourceChangeCoordinator.Outcome,
        candidate: Candidate,
        ext: Extension,
        container: ModelContainer
    ) async -> MissingSourceRebindResult.Status {
        if outcome.keptOldBook { return .keptOldBook(failedChapters: outcome.copyReport.failed) }
        var polls = 0
        while BookSourceChangeCoordinator.shared.isRunning, polls < Self.cleanupPollLimit {
            try? await Task.sleep(nanoseconds: Self.cleanupPollNanoseconds)
            polls += 1
        }
        do {
            guard try await Self.storedPackageId(bookId: outcome.newBookId, container: container) == ext.packageId else {
                AppLogger.shared.log("❌ [SourceRebind] \(candidate.bookId) → \(outcome.newBookId): không thấy truyện ở nguồn mới sau khi chuyển")
                return .failed(message: "không thấy truyện ở nguồn mới sau khi chuyển")
            }
            guard try await Self.storedPackageId(bookId: candidate.bookId, container: container) == nil else {
                AppLogger.shared.log("❌ [SourceRebind] \(candidate.bookId) → \(outcome.newBookId): bản cũ chưa xoá được")
                return .keptOldBook(failedChapters: 0)
            }
        } catch {
            AppLogger.shared.log("❌ [SourceRebind] Không kiểm lại được \(candidate.bookId): \(error.localizedDescription)")
            return .failed(message: "không kiểm lại được sau khi chuyển")
        }
        return .switched(unreadableChapters: outcome.copyReport.unreadable)
    }

    /// Gắn lại tại chỗ: `.switched` khi kho dữ liệu đã ghi tiện ích mới.
    func verifiedInPlaceStatus(
        _ candidate: Candidate,
        ext: Extension,
        container: ModelContainer
    ) async -> MissingSourceRebindResult.Status {
        do {
            let stored = try await Self.storedPackageId(bookId: candidate.bookId, container: container)
            guard stored == ext.packageId else {
                AppLogger.shared.log("❌ [SourceRebind] \(candidate.bookId): ghi xong nhưng đọc lại ra \(stored ?? "nil")")
                return .failed(message: "ghi xong nhưng đọc lại vẫn là nguồn cũ")
            }
            return .switched(unreadableChapters: 0)
        } catch {
            AppLogger.shared.log("❌ [SourceRebind] Không kiểm lại được \(candidate.bookId): \(error.localizedDescription)")
            return .failed(message: "không kiểm lại được sau khi chuyển")
        }
    }

    /// Tiện ích nguồn đang ghi trong kho dữ liệu, đọc bằng context mới (không lấy giá trị chưa lưu của context main).
    /// `nil` = không còn truyện này.
    nonisolated static func storedPackageId(bookId: String, container: ModelContainer) async throws -> String? {
        try await Task.detached(priority: .userInitiated) {
            let context = ModelContext(container)
            var descriptor = FetchDescriptor<Book>(predicate: #Predicate { $0.bookId == bookId })
            descriptor.fetchLimit = 1
            return try context.fetch(descriptor).first?.extensionPackageId
        }.value
    }
}
