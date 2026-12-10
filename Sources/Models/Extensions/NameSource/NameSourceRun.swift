import Foundation

/// **Lần lấy name gần nhất** của một truyện (plan `2026-12-10-plan-name-extension.md`, anh Bửu chọn "nhớ lần gần nhất"):
/// tiện ích, link đã lấy, các bộ name thô và trạng thái duyệt từng bộ (hàng đã lọc + chỉnh tay + số đã lưu). Lưu ở
/// `NameSourceResultStore`; lấy lần mới ⇒ đè.
struct NameSourceRun: Codable, Sendable, Equatable {
    /// Trạng thái duyệt một bộ — khoá theo `NameSourcePack.id`.
    struct PackReview: Codable, Sendable, Equatable {
        /// Hàng của bộ (đã tách, đã gạch theo luật, đã tra từ điển, kèm chỉnh tay ở màn duyệt).
        var names: [AIExtractedName]
        /// Dòng không thành hàng (sai dạng, khoá lặp) — tính vào "loại".
        var droppedCount: Int
        /// Tổng số name đã lưu từ bộ này (cộng dồn qua các lần Lưu); `nil` = chưa lưu lần nào.
        var savedCount: Int?

        var totalLines: Int { names.count + droppedCount }
        var keptCount: Int { names.filter { $0.localStrike == nil }.count }
        var removedCount: Int { totalLines - keptCount }
        /// Hàng giữ mà chưa có trong Name / VP nào (nhóm "từ mới" của màn duyệt).
        var newCount: Int { names.filter { $0.localStrike == nil && $0.meaningStatus == .new }.count }
    }

    var packageId: String
    var extensionName: String
    /// Link truyện đã đưa vào `name.js`.
    var link: String
    /// Tên truyện script trả (có thể rỗng).
    var bookTitle: String
    var fetchedAt: Date
    var packs: [NameSourcePack]
    var reviews: [String: PackReview]

    func review(for packId: String) -> PackReview? {
        reviews[packId]
    }
}
