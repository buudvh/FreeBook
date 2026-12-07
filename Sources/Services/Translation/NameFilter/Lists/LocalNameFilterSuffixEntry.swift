import Foundation

/// Một mục trong **danh sách hiệu lực** "Hậu tố" (hoặc "Tiền tố") của Lọc name local = danh sách gốc đóng trong app
/// (`NameFilterSuffixes.txt` / `NameFilterPrefixes.txt`) trộn lớp riêng của người dùng (`LocalNameFilterSuffixOverrides`).
/// Màn danh sách vẽ thẳng từ đây; bộ lọc nhận **mọi** mục dưới dạng `LocalNameFilter.Suffix`
/// (`LocalNameFilterSuffixStore.allSuffixes()` / `LocalNameFilterPrefixStore.allPrefixes()`) — từ cách A (2026-11-27) danh
/// sách chỉ dùng để ghép nghĩa, không còn bật / tắt.
struct LocalNameFilterSuffixEntry: Identifiable, Equatable, Sendable {
    enum Origin: Equatable, Sendable {
        /// Có trong `NameFilterSuffixes.txt` của app.
        case bundled
        /// Người dùng tự thêm (khoá không có trong bản gốc).
        case userAdded
    }

    /// Phần sửa được của một đuôi.
    struct Value: Codable, Equatable, Hashable, Sendable {
        var meaning: String
        var kind: LocalNameFilter.SuffixKind
        var position: LocalNameFilter.MeaningPosition
    }

    /// Định danh một mục: chữ + Phân loại. Từ 2026-12-07 mỗi loại một danh sách riêng ⇒ cùng chữ được có ở nhiều loại
    /// (宫 Địa danh "cung", 宫 Nhân danh "cung chủ"), trùng chỉ xét trong một loại.
    struct ItemKey: Hashable, Sendable {
        let key: String
        let kind: LocalNameFilter.SuffixKind
    }

    /// 1–6 chữ Hán, ví dụ `城`, `山脉`, `公司`.
    let key: String
    let value: Value
    let origin: Origin
    /// Giá trị của bản gốc; `nil` với đuôi tự thêm.
    let bundledValue: Value?

    /// Chữ + loại — cùng chữ ở hai loại là hai hàng (`ForEach` không được trùng id).
    var id: String { "\(value.kind.rawValue):\(key)" }
    var itemKey: ItemKey { ItemKey(key: key, kind: value.kind) }
    var meaning: String { value.meaning }
    var kind: LocalNameFilter.SuffixKind { value.kind }
    var position: LocalNameFilter.MeaningPosition { value.position }

    /// Đuôi gốc đã đổi nghĩa / loại / vị trí (khác bản gốc).
    var isEdited: Bool {
        origin == .bundled && bundledValue != nil && value != bundledValue
    }

    /// Đúng dạng bộ lọc dùng.
    var suffix: LocalNameFilter.Suffix {
        LocalNameFilter.Suffix(key: key, meaning: value.meaning, kind: value.kind, position: value.position)
    }
}
