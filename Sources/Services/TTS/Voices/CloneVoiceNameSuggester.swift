import Foundation

/// **Tự điền tên giọng clone khi lấy mẫu từ giọng TTS khác** (1.3.1395): tên gợi ý là tên giọng
/// nguồn, trùng với giọng đã có của trình đích (clone + preset) thì thêm hậu tố ` (2)`, ` (3)`…
/// để danh sách không có hai hàng trùng tên.
enum CloneVoiceNameSuggester {
    /// Tên duy nhất từ `base`: cắt khoảng trắng hai đầu, so trùng không phân biệt hoa thường.
    /// `base` đã mang hậu tố ` (n)` mà vẫn trùng ⇒ tăng `n` (`X (2)` → `X (3)`), không chồng
    /// thành `X (2) (2)`. `base` rỗng ⇒ trả rỗng (bên gọi không tự điền).
    static func uniqueName(base: String, taken: [String]) -> String {
        let trimmed = base.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let takenKeys = Set(taken.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        var candidate = trimmed
        while takenKeys.contains(candidate.lowercased()) {
            candidate = incremented(candidate)
        }
        return candidate
    }

    /// `X` → `X (2)`; `X (n)` → `X (n + 1)`.
    private static func incremented(_ name: String) -> String {
        guard name.hasSuffix(")"), let open = name.lastIndex(of: "(") else {
            return name + " (2)"
        }
        let digits = name[name.index(after: open)..<name.index(before: name.endIndex)]
        let stem = String(name[..<open]).trimmingCharacters(in: .whitespaces)
        guard !stem.isEmpty, !digits.isEmpty, digits.allSatisfy(\.isNumber),
              let number = Int(digits) else {
            return name + " (2)"
        }
        return "\(stem) (\(number + 1))"
    }
}

extension CloneVoiceNameSuggester {
    /// Trạng thái tự điền tên của một sheet nhân bản giọng (VieNeu / DongLao dùng chung khuôn):
    /// còn tự điền khi ô tên trống hoặc đang giữ đúng tên app tự điền (`autoFilledName`); anh tự
    /// sửa thành tên khác thì khoá (đổi giọng nguồn không ghi đè), xoá trắng thì mở lại. Rời tab
    /// "TTS khác" sang Thu âm / Chọn file mà tên vẫn là tên tự điền ⇒ xoá tên + quên tên gốc.
    struct AutoName {
        /// Tên app vừa tự điền; rỗng = chưa tự điền / đã quên.
        private(set) var autoFilledName = ""
        /// Tên giọng nguồn gốc (chưa thêm hậu tố) — đổi đích VieNeu Nano/Turbo/Cả hai thì tính lại
        /// hậu tố từ tên này theo danh sách trùng của đích mới.
        private(set) var baseName = ""

        /// Tự điền từ tên giọng nguồn `base` nếu ô tên còn "của app" (trống hoặc tên tự điền cũ).
        mutating func apply(base: String, taken: [String], name: inout String) {
            let trimmedBase = base.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedBase.isEmpty else { return }
            baseName = trimmedBase
            guard name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || name == autoFilledName else { return }
            let suggestion = CloneVoiceNameSuggester.uniqueName(base: trimmedBase, taken: taken)
            guard !suggestion.isEmpty else { return }
            name = suggestion
            autoFilledName = suggestion
        }

        /// Tính lại hậu tố theo `taken` mới (đổi đích VieNeu) — chỉ khi tên còn là tên tự điền.
        mutating func reapply(taken: [String], name: inout String) {
            guard !baseName.isEmpty, !autoFilledName.isEmpty, name == autoFilledName else { return }
            apply(base: baseName, taken: taken, name: &name)
        }

        /// Quên tên tự điền: ô tên đang giữ đúng tên đó thì xoá trắng (tên anh tự gõ giữ nguyên).
        mutating func clearIfAuto(name: inout String) {
            if !autoFilledName.isEmpty, name == autoFilledName {
                name = ""
            }
            autoFilledName = ""
            baseName = ""
        }
    }
}
