import Foundation

/// Một **bộ name** do tiện ích loại `name` trả về (`name.js`, `ExtensionManager+NameSource`) — vd một gói `namesys.php`
/// của một nguồn Sangtacviet, hay danh sách `COMMON` của Wikidich. Plan `Docs/Plans/2026-12-10-plan-name-extension.md`.
///
/// - `content`: chữ `Trung=Nghĩa` nguyên văn của script (ngăn bằng xuống dòng hoặc `$`); app tự tách và lọc
///   (`NameSourceLineFilter`).
/// - `error` khác rỗng ⇒ nguồn này không tải được (thẻ đỏ ở danh sách bộ, `link` = URL cho "Mở link lỗi").
/// - `id` do app gán theo vị trí (`pack-<k>`), ổn định trong một lần lấy — trạng thái duyệt từng bộ khoá theo nó.
struct NameSourcePack: Codable, Sendable, Identifiable, Equatable {
    var id: String
    var title: String
    var source: String
    var content: String
    var error: String?
    var link: String?

    /// Kết quả một lần chạy `name.js`: tên truyện (script có thể bỏ trống) + các bộ theo thứ tự script trả.
    struct Batch: Sendable, Equatable {
        var title: String
        var packs: [NameSourcePack]
    }

    var hasError: Bool {
        !(error ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Nhãn ngắn của bộ cho tiêu đề màn duyệt / thẻ: "<nguồn> · <tên bộ>", thiếu phần nào thì bỏ phần đó.
    var displayTitle: String {
        let parts = [source, title].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return parts.isEmpty ? "Bộ name" : parts.joined(separator: " · ")
    }
}
