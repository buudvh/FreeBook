import Foundation

/// Trạng thái khoá của một chương, suy từ hai cờ `lock` / `pay` mà script `toc` trả về. Lưu ở cột `access` của `ChapterStore`.
public enum ChapterAccess: Int, Codable, Sendable {
    /// Miễn phí, hoặc nguồn không cho biết.
    case free = 0
    /// Đang khoá.
    case locked = 1
    /// Chương trả phí đã mở khoá.
    case purchased = 2

    /// `lock` thiếu (`nil`) mà `pay` bật ⇒ coi là khoá: nhiều tiện ích chỉ trả `pay`, không cho biết đã mua hay chưa.
    public static func resolve(lock: Bool?, pay: Bool?) -> ChapterAccess {
        if lock == true { return .locked }
        guard pay == true else { return .free }
        return lock == nil ? .locked : .purchased
    }

    /// Bỏ ký hiệu ổ khoá / chìa khoá tiện ích tự ghép ở **cuối** tên chương — mục lục đã vẽ icon riêng. Chương không có
    /// cờ thì giữ nguyên tên, không thì mất dấu khoá duy nhất.
    public func strippingMark(_ title: String) -> String {
        guard self != .free else { return title }
        var scalars = title.unicodeScalars
        var foundMark = false
        while let last = scalars.last {
            if Self.markScalars.contains(last) {
                foundMark = true
            } else if !Self.isFiller(last) {
                break
            }
            scalars.removeLast()
        }
        guard foundMark, !scalars.isEmpty else { return title }
        return String(scalars)
    }

    /// 🔏 🔐 🔑 🔒 🔓
    private static let markScalars: ClosedRange<Unicode.Scalar> = "\u{1F50F}"..."\u{1F513}"

    /// Khoảng trắng và ký tự chọn kiểu hiển thị (U+FE0E / U+FE0F) đi kèm ký hiệu.
    private static func isFiller(_ scalar: Unicode.Scalar) -> Bool {
        scalar.properties.isWhitespace || scalar == "\u{FE0E}" || scalar == "\u{FE0F}"
    }
}
