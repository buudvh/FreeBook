import SwiftUI

/// Phần **tiền tố / hậu tố đang áp** cần gạch chân màu nhấn ở hàng chữ gốc + hàng token của màn Sửa từ (1.3.1181, bản gọn
/// anh Bửu duyệt 2026-12-01: "trong màn hình sửa hãy hiển thị gạch chân tiền tố hậu tố để biết là có áp dụng tiền tố hậu
/// tố"). Màn duyệt Lọc name local đặt qua `.environment(\.dictEntryAffixUnderline, …)` lên `DictEntryEditSheet` (dựng từ
/// `LocalNameFilterAffixHighlight`); nơi khác không đặt ⇒ `nil` ⇒ như cũ. Chỉ áp khi từ gốc đang hiện **trùng** `key` (đổi chữ
/// gốc bằng bút chì ⇒ thôi gạch).
///
/// Đi đường môi trường vì `DictEntryEditSheet.swift` đã chạm trần 400 dòng: các hàng ở `+Rows` (extension, không khai được
/// `@Environment`) đọc qua `Reader`. Sheet con mở từ màn Sửa từ (Thêm / Sửa tiền tố, hậu tố) đặt lại `nil`.
struct DictEntryEditAffixUnderline: Equatable {
    /// Từ gốc (đã cắt khoảng trắng hai đầu) mà các vùng áp vào.
    let key: String
    /// Vùng UTF-16 trên `key` — cùng hệ toạ độ với ô chữ / token của màn Sửa từ.
    let ranges: [NSRange]

    /// Ô chữ / token `range` (UTF-16) nằm trọn trong một vùng tiền tố / hậu tố, khi từ gốc đang hiện là `displayKey`.
    func covers(_ range: NSRange, in displayKey: String) -> Bool {
        guard displayKey == key, range.length > 0 else { return false }
        return ranges.contains { NSIntersectionRange($0, range).length == range.length }
    }

    fileprivate struct EnvironmentKeyType: EnvironmentKey {
        static let defaultValue: DictEntryEditAffixUnderline? = nil
    }

    /// Đọc giá trị môi trường cho các hàng của `DictEntryEditSheet` (extension không có `@Environment` riêng).
    struct Reader<Content: View>: View {
        @Environment(\.dictEntryAffixUnderline) private var underline
        @ViewBuilder let content: (DictEntryEditAffixUnderline?) -> Content

        var body: some View {
            content(underline)
        }
    }
}

extension EnvironmentValues {
    var dictEntryAffixUnderline: DictEntryEditAffixUnderline? {
        get { self[DictEntryEditAffixUnderline.EnvironmentKeyType.self] }
        set { self[DictEntryEditAffixUnderline.EnvironmentKeyType.self] = newValue }
    }
}
