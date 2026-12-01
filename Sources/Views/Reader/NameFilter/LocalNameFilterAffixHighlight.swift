import SwiftUI

/// **Gạch chân tiền tố / hậu tố đang áp** (1.3.1181, anh Bửu: "Ở ngoài list duyệt và trong màn hình sửa hãy hiển thị gạch
/// chân tiền tố hậu tố để biết là có áp dụng tiền tố hậu tố") — hàng của màn duyệt Lọc name local
/// (`ReaderAINameReviewCardView`) và hàng chữ gốc + hàng token của màn Sửa từ (`editUnderline` ⇒
/// `DictEntryEditAffixUnderline`, bản gọn anh Bửu duyệt 2026-12-01).
///
/// Suy **lúc hiện** từ chữ Hán + nghĩa đang có, không lưu gì: tiền tố dài nhất của danh sách hiệu lực của truyện nằm ở đầu
/// chữ Hán (còn ≥ 1 chữ phía sau) mà nghĩa có đúng nghĩa của nó ở đúng chỗ theo vị trí ("lão " ở đầu với vị trí trước,
/// " lão" ở cuối với vị trí sau) ⇒ gạch chân cả phần chữ Hán lẫn phần nghĩa đó; hậu tố tương tự ở cuối. So chữ **phân biệt
/// hoa thường**: "Côn Luân Thần Cung" (nghĩa từ điển cả từ) không khớp hậu tố "cung" ⇒ không gạch — đúng là hậu tố không được
/// áp. Nghĩa người dùng tự gõ mà có phần đó ở đúng chỗ cũng được gạch (nghĩa vẫn mang tiền tố / hậu tố). Name tắt "Áp dụng
/// tiền tố, hậu tố" ⇒ nghĩa ghép không có phần đó ⇒ không gạch.
///
/// Danh sách hiệu lực (Riêng truyện trước Chung, mục đầu thắng) chụp **một lần** lúc dựng — màn duyệt dựng lại sau mỗi lần
/// thêm / sửa / xoá tiền tố, hậu tố.
struct LocalNameFilterAffixHighlight {
    /// Phần cần gạch chân của một name (số `Character`).
    struct Marks: Equatable {
        var keyHead = 0
        var keyTail = 0
        var meaningHead = 0
        var meaningTail = 0

        var isEmpty: Bool { keyHead == 0 && keyTail == 0 }
    }

    private let prefixes: [String: LocalNameFilter.Suffix]
    private let suffixes: [String: LocalNameFilter.Suffix]
    private let prefixMaxLength: Int
    private let suffixMaxLength: Int

    init(bookId: String) {
        self.init(
            prefixes: LocalNameFilterPrefixStore.shared.allPrefixes(bookId: bookId),
            suffixes: LocalNameFilterSuffixStore.shared.allSuffixes(bookId: bookId)
        )
    }

    init(prefixes: [LocalNameFilter.Suffix], suffixes: [LocalNameFilter.Suffix]) {
        let prefixTable = Self.table(prefixes)
        let suffixTable = Self.table(suffixes)
        self.prefixes = prefixTable
        self.suffixes = suffixTable
        prefixMaxLength = prefixTable.keys.map(\.count).max() ?? 0
        suffixMaxLength = suffixTable.keys.map(\.count).max() ?? 0
    }

    private static func table(_ items: [LocalNameFilter.Suffix]) -> [String: LocalNameFilter.Suffix] {
        var table: [String: LocalNameFilter.Suffix] = [:]
        for item in items where !item.key.isEmpty && !item.meaning.isEmpty && table[item.key] == nil {
            table[item.key] = item
        }
        return table
    }

    /// Phần đang áp của `key` với nghĩa `meaning`; `nil` = không có tiền tố / hậu tố nào đang áp.
    func marks(key: String, meaning: String) -> Marks? {
        let chars = Array(key)
        guard chars.count >= 2, !meaning.isEmpty else { return nil }
        var marks = Marks()
        for length in stride(from: min(prefixMaxLength, chars.count - 1), through: 1, by: -1) {
            guard let prefix = prefixes[String(chars[0..<length])],
                  let side = Self.side(of: prefix, in: meaning) else { continue }
            marks.keyHead = length
            Self.mark(&marks, side: side, length: prefix.meaning.count)
            break
        }
        for length in stride(from: min(suffixMaxLength, chars.count - 1 - marks.keyHead), through: 1, by: -1) {
            guard let suffix = suffixes[String(chars[(chars.count - length)...])],
                  let side = Self.side(of: suffix, in: meaning) else { continue }
            marks.keyTail = length
            Self.mark(&marks, side: side, length: suffix.meaning.count)
            break
        }
        return marks.isEmpty ? nil : marks
    }

    private enum Side { case head, tail }

    /// Nghĩa của mục nằm ở đầu (vị trí trước) / cuối (vị trí sau) của `meaning`, cách phần còn lại một dấu cách.
    private static func side(of item: LocalNameFilter.Suffix, in meaning: String) -> Side? {
        switch item.position {
        case .before: return meaning.hasPrefix(item.meaning + " ") ? .head : nil
        case .after: return meaning.hasSuffix(" " + item.meaning) ? .tail : nil
        }
    }

    /// Một phía của nghĩa chỉ gạch một phần (mục ghi trước giữ).
    private static func mark(_ marks: inout Marks, side: Side, length: Int) {
        switch side {
        case .head where marks.meaningHead == 0: marks.meaningHead = length
        case .tail where marks.meaningTail == 0: marks.meaningTail = length
        default: break
        }
    }

    // MARK: - Chữ có gạch chân

    /// `text` với `head` chữ đầu và `tail` chữ cuối gạch chân **màu nhấn** (khác gạch chân của vùng chọn ở hàng chữ gốc màn
    /// Sửa từ). Ghép `Text` nên nơi dùng vẫn gắn được `.font` / `.strikethrough` lên cả chuỗi.
    static func underlined(_ text: String, head: Int, tail: Int) -> Text {
        let chars = Array(text)
        let head = min(max(head, 0), chars.count)
        let tail = min(max(tail, 0), chars.count - head)
        guard head > 0 || tail > 0 else { return Text(verbatim: text) }
        var result = Text(verbatim: "")
        if head > 0 { result = result + Text(verbatim: String(chars[0..<head])).underline(true, color: .accentColor) }
        let middle = String(chars[head..<(chars.count - tail)])
        if !middle.isEmpty { result = result + Text(verbatim: middle) }
        if tail > 0 {
            result = result + Text(verbatim: String(chars[(chars.count - tail)...])).underline(true, color: .accentColor)
        }
        return result
    }

    /// Vùng gạch chân cho hàng chữ gốc + hàng token của màn Sửa từ (UTF-16 trên chữ Hán đã cắt khoảng trắng); `nil` = không
    /// có tiền tố / hậu tố nào đang áp.
    func editUnderline(key rawKey: String, meaning: String) -> DictEntryEditAffixUnderline? {
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let marks = marks(key: key, meaning: meaning) else { return nil }
        let chars = Array(key)
        let total = (key as NSString).length
        var ranges: [NSRange] = []
        if marks.keyHead > 0 {
            ranges.append(NSRange(location: 0, length: (String(chars[0..<marks.keyHead]) as NSString).length))
        }
        if marks.keyTail > 0 {
            let length = (String(chars[(chars.count - marks.keyTail)...]) as NSString).length
            ranges.append(NSRange(location: total - length, length: length))
        }
        return DictEntryEditAffixUnderline(key: key, ranges: ranges)
    }

    /// Chữ Hán có gạch chân phần tiền tố / hậu tố; không có ⇒ chữ trơn.
    func keyText(_ key: String, meaning: String) -> Text {
        guard let marks = marks(key: key, meaning: meaning) else { return Text(verbatim: key) }
        return Self.underlined(key, head: marks.keyHead, tail: marks.keyTail)
    }

    /// Nghĩa có gạch chân phần nghĩa của tiền tố / hậu tố; không có ⇒ chữ trơn.
    func meaningText(_ meaning: String, key: String) -> Text {
        guard let marks = marks(key: key, meaning: meaning) else { return Text(verbatim: meaning) }
        return Self.underlined(meaning, head: marks.meaningHead, tail: marks.meaningTail)
    }
}
