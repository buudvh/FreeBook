import Foundation

/// Tách + lọc dòng `Trung=Nghĩa` của một bộ name lấy từ tiện ích (plan `2026-12-10-plan-name-extension.md` mục 6 bước 3–4).
/// Thuần, không I/O, gọi được ngoài main (bộ vài nghìn dòng).
///
/// **Tách dòng** y trang tham khảo `get-name.js` (`normalizeNameContent` + `splitNameLine`): `\r\n` / `\r` ⇒ `\n`, bỏ `$`
/// đầu nội dung, `\n` + khoảng trắng + `$` ⇒ `\n`, mọi `$` còn lại ⇒ xuống dòng; mỗi dòng trim, bỏ `$` đầu rồi trim lại;
/// dòng rỗng bỏ. Dòng hợp lệ có **đúng một** `=` và không ở đầu — khoá / nghĩa trim. Khoá lặp trong bộ: giữ dòng đầu.
///
/// **Luật** xét theo `NameSourceFilterRule.allCases`, luật đầu khớp thắng. "Chữ Hán" = `ChineseCharacterClassifier.isHan`
/// (rộng hơn dải `㐀-鿿豈-﫿` của web: nhận cả khối mở rộng — chữ hiếm của tên truyện không bị coi là "ký tự
/// lạ"). Dòng sai dạng không thành hàng (không có khoá để lưu) mà đếm vào `droppedCount`, cùng dòng khoá lặp.
///
/// **Gạch**: hàng bị luật loại ⇒ `localStrike = .autoFiltered` + `autoFilterReason` + bỏ tích. Hàng anh ↶ phục hồi giữ
/// `autoFilterReason` mà không gạch ⇒ `reapply` (đổi luật) không gạch lại; hàng anh tự gạch (bỏ lần này / không phải name)
/// không bị đụng.
enum NameSourceLineFilter {
    /// Một dòng đã tách.
    struct Line: Equatable, Sendable {
        let key: String
        let value: String
        let isValidFormat: Bool
    }

    /// Kết quả dựng một bộ: các hàng (đã gạch theo luật, **chưa** tra từ điển) + số dòng không thành hàng.
    struct Built: Sendable {
        var names: [AIExtractedName]
        /// Dòng sai dạng + dòng khoá lặp.
        var droppedCount: Int
    }

    /// Ký tự đặc biệt của luật `meaningSpecialCharacters` (web: `/[@\/\\\[\]{}_+=*^%$#<>|~\`]/`).
    private static let specialMeaningCharacters = Set("@/\\[]{}_+=*^%$#<>|~`")
    /// Ký tự không phải chữ Hán vẫn được phép trong khoá (web: `·` U+00B7, `•` U+2022).
    private static let allowedKeySymbols: Set<Character> = ["\u{00B7}", "\u{2022}"]
    private static let capitalLocale = Locale(identifier: "vi_VN")

    // MARK: - Tách dòng

    static func lines(from content: String) -> [Line] {
        var text = content.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        if text.hasPrefix("$") { text.removeFirst() }
        text = text.replacingOccurrences(of: "\\n\\s*\\$", with: "\n", options: .regularExpression)
        text = text.replacingOccurrences(of: "$", with: "\n")
        var result: [Line] = []
        for raw in text.split(separator: "\n", omittingEmptySubsequences: true) {
            var line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.hasPrefix("$") { line.removeFirst() }
            line = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let parts = line.split(separator: "=", omittingEmptySubsequences: false)
            guard parts.count == 2, !parts[0].isEmpty else {
                result.append(Line(key: line, value: "", isValidFormat: false))
                continue
            }
            result.append(Line(
                key: parts[0].trimmingCharacters(in: .whitespacesAndNewlines),
                value: parts[1].trimmingCharacters(in: .whitespacesAndNewlines),
                isValidFormat: true
            ))
        }
        return result
    }

    // MARK: - Luật

    /// Lý do loại của một cặp khoá / nghĩa hợp lệ theo các luật đang bật; `nil` = giữ.
    static func reason(key: String, value: String, rules: Set<NameSourceFilterRule>, blocked: Set<String>) -> NameSourceFilterRule? {
        let hanCount = key.reduce(0) { $0 + (ChineseCharacterClassifier.isHan($1) ? 1 : 0) }
        for rule in NameSourceFilterRule.allCases where rules.contains(rule) {
            let hit: Bool
            switch rule {
            case .invalidFormat: hit = false
            case .noHan: hit = hanCount == 0
            case .strangeCharacters:
                hit = key.contains { !ChineseCharacterClassifier.isHan($0) && !allowedKeySymbols.contains($0) }
            case .singleHan: hit = hanCount == 1
            case .tooLong: hit = hanCount > NameSourceFilterRule.maxHanCount
            case .meaningSameAsKey: hit = key == value
            case .meaningHasHan: hit = value.contains { ChineseCharacterClassifier.isHan($0) }
            case .meaningSpecialCharacters: hit = value.contains { specialMeaningCharacters.contains($0) }
            case .meaningNotCapitalized: hit = !hasCapitalizedWord(value)
            case .notAName: hit = blocked.contains(key)
            }
            if hit { return rule }
        }
        return nil
    }

    /// Có ít nhất một từ (tách theo khoảng trắng) mở đầu bằng chữ hoa (web: `first === toUpper && first !== toLower`).
    static func hasCapitalizedWord(_ value: String) -> Bool {
        value.split(whereSeparator: \.isWhitespace).contains { word in
            guard let first = word.first else { return false }
            let text = String(first)
            return text == text.uppercased(with: capitalLocale) && text != text.lowercased(with: capitalLocale)
        }
    }

    // MARK: - Dựng / áp lại

    /// Dựng các hàng của một bộ (mọi hàng chọn sẵn; hàng bị luật loại thì gạch + bỏ tích).
    static func build(content: String, rules: Set<NameSourceFilterRule>, blocked: Set<String>) -> Built {
        var names: [AIExtractedName] = []
        var seenKeys = Set<String>()
        var dropped = 0
        for line in lines(from: content) {
            guard line.isValidFormat, seenKeys.insert(line.key).inserted else {
                dropped += 1
                continue
            }
            var item = AIExtractedName(
                original: line.key,
                suggestedMeaning: line.value,
                category: "Tên riêng",
                occurrenceCount: 1,
                isSelected: true
            )
            if let rule = reason(key: line.key, value: line.value, rules: rules, blocked: blocked) {
                item.localStrike = .autoFiltered
                item.autoFilterReason = rule.rawValue
                item.isSelected = false
            }
            names.append(item)
        }
        return Built(names: names, droppedCount: dropped)
    }

    /// Áp lại luật (đổi ở sheet "Luật lọc") lên các hàng đang duyệt, giữ chỉnh tay: nghĩa đã sửa (luật xét trên khoá /
    /// nghĩa **hiện tại**), hàng anh tự gạch, hàng anh đã ↶ phục hồi.
    static func reapply(_ names: [AIExtractedName], rules: Set<NameSourceFilterRule>, blocked: Set<String>) -> [AIExtractedName] {
        names.map { item in
            var copy = item
            let rule = reason(key: item.original, value: item.suggestedMeaning, rules: rules, blocked: blocked)
            if item.localStrike == .autoFiltered {
                if let rule {
                    copy.autoFilterReason = rule.rawValue
                } else {
                    copy.localStrike = nil
                    copy.autoFilterReason = nil
                    copy.isSelected = copy.isPreselectedForReview
                }
            } else if item.autoFilterReason != nil {
                // Anh đã phục hồi: không gạch lại; hết bị luật nào loại thì bỏ dấu.
                copy.autoFilterReason = rule?.rawValue
            } else if item.localStrike == nil, let rule {
                copy.localStrike = .autoFiltered
                copy.autoFilterReason = rule.rawValue
                copy.isSelected = false
            }
            return copy
        }
    }
}
