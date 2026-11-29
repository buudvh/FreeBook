import Foundation

/// Đợt 9 (2026-11-29, `lacpipe.py` › "Đợt 9 (B1)"; đo trên truyện thứ 12 anh Bửu gửi — truyện tu tiên ghi tên kỹ năng / pháp
/// bảo trong 【】): `bracket_fragment` — name chưa có, xuất hiện ≥ 3 lần, mà ≥ 60 % số lần nằm **bên trong** một đoạn 【…】
/// dài hơn nó và không đoạn nào đúng bằng nó ⇒ mảnh của tên dài (中天正本 ⊂ 【中天正本冲和炁】, 入海玄 ⊂ 【走蛟入海玄真秘要】,
/// 丹阳真人 ⊂ 【含光丹阳真人】). Nội dung ngoặc tách ở : ： ( （ ) ） 、 ， , · khoảng trắng trước khi so, để bảng hệ thống kiểu
/// 【技艺:五禽拳桩功(入门)】 cho ra đoạn 五禽拳桩功 đúng bằng tên — tên kỹ năng đó giữ. Python 11 truyện: không đổi hàng nào;
/// truyện thứ 12: bỏ 13 mảnh, không mất name nào.
extension LocalNameFilterJunkRules {
    /// `BRACKET_RE`: `【([^【】\n]{1,30})】` — nội dung 1–30 chữ, không chứa 【 / 】 / xuống dòng.
    private static let bracketMaxLength = 30
    private static let bracketFragmentMinCount = 3
    private static let bracketFragmentRatio = 0.6
    private static let openBracket: UInt16 = 0x3010
    private static let closeBracket: UInt16 = 0x3011
    private static let newline: UInt16 = 0x0A
    /// `BRACKET_SPLIT`: `[:：()（）、，,·\s]`.
    private static let bracketSeparators: Set<Character> = [":", "：", "(", ")", "（", "）", "、", "，", ",", "·"]

    /// `bracket_segments()`: các đoạn trong 【…】 của chữ truyện (`LocalNameFilterLACCounts.fullText`) → số lần.
    static func bracketSegments(in text: [UInt16]) -> [Word: Int] {
        var segments: [Word: Int] = [:]
        var index = 0
        let count = text.count
        while index < count {
            guard text[index] == openBracket else {
                index += 1
                continue
            }
            var end = index + 1
            while end < count, text[end] != closeBracket, text[end] != openBracket, text[end] != newline { end += 1 }
            guard end < count, text[end] == closeBracket else {
                // 【 mở mới / xuống dòng / hết chữ trước 】 ⇒ không khớp ở đây, quét tiếp từ chỗ dừng.
                index = end
                continue
            }
            let content = String(decoding: text[(index + 1)..<end], as: UTF16.self)
            if (1...bracketMaxLength).contains(content.unicodeScalars.count) {
                for piece in content.split(whereSeparator: { bracketSeparators.contains($0) || $0.isWhitespace }) {
                    segments[Word(String(piece)), default: 0] += 1
                }
            }
            index = end + 1
        }
        return segments
    }

    /// `bracket_fragment(w)`.
    func isBracketFragment(_ word: Word) -> Bool {
        guard !bracketSegments.isEmpty, bracketSegments[word] == nil else { return false }
        let total = word.ruleHanUnits.map { counter.count(units: $0) } ?? counts.countInFullText(word.utf16Units)
        guard total >= Self.bracketFragmentMinCount else { return false }
        var inside = 0
        for (segment, times) in bracketSegments where segment.count > word.count && Self.contains(segment, word) {
            inside += times
        }
        return Double(inside) >= Self.bracketFragmentRatio * Double(total)
    }

    /// `w in s` của Python trên code point.
    private static func contains(_ haystack: Word, _ needle: Word) -> Bool {
        let hay = haystack.scalars
        let pin = needle.scalars
        guard !pin.isEmpty, pin.count <= hay.count else { return false }
        for start in 0...(hay.count - pin.count) {
            var matched = true
            for offset in 0..<pin.count where hay[start + offset] != pin[offset] {
                matched = false
                break
            }
            if matched { return true }
        }
        return false
    }
}

extension LocalNameFilterRules.Reason {
    /// Đợt 9 (B1): mảnh của tên kỹ năng / pháp bảo trong 【】 (中天正本 ⊂ 【中天正本冲和炁】).
    static let bracketFragment = "bracket_fragment"
}
