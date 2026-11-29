import Foundation

/// Bộ đọc chữ / số tiếng Việt dùng chung cho mọi trình đọc offline: biến chữ số, ngày, giờ, tiền, đơn vị, số La Mã… thành
/// chữ đọc được, và dọn ký hiệu. Code dời **nguyên văn** từ `TextPreprocessor` (trước là `processVietnameseText`); mỗi
/// bước là một `VietnameseReadingRule` có tên, chạy đúng thứ tự `VietnameseReadingRule.allCases`.
///
/// Thuần (không trạng thái, không actor) — gọi được đồng bộ từ mọi luồng. Phần theo nhóm ở `+Dates`, `+Units`,
/// `+Currency`, `+Roman`.
enum VietnameseTextNormalizer {
    typealias MatchReplacer = (NSTextCheckingResult, NSString) -> String?

    /// NFC rồi áp mọi luật trừ `skipping`. `numericNormalization == false` (công tắc "Chuẩn hóa cách đọc số" tắt) ⇒ bỏ
    /// mọi luật đọc số, ba luật dọn chữ vẫn chạy.
    static func normalize(
        _ text: String,
        numericNormalization: Bool,
        skipping skipped: Set<VietnameseReadingRule> = []
    ) -> String {
        var e = text.precomposedStringWithCanonicalMapping
        // Cổng chặn theo chữ số: phần lớn luật đọc số **bắt buộc** có `\d` mới khớp được gì, mà đoạn văn xuôi không có
        // chữ số nào là trường hợp phổ biến nhất trong tiểu thuyết. `.decimalDigits` phủ cả chữ số full-width. Tính lười
        // ngay trước luật cần cổng đầu tiên; một khi đã có chữ số thì giữ (luật sau đổi số thành chữ không làm sai cổng).
        var hasDigit: Bool?
        for rule in VietnameseReadingRule.allCases where !skipped.contains(rule) {
            if rule.isNumeric, !numericNormalization { continue }
            if rule.requiresDigit {
                if hasDigit == nil { hasDigit = e.rangeOfCharacter(from: .decimalDigits) != nil }
                guard hasDigit == true else { continue }
            }
            e = rule.apply(to: e)
            // Luật ngoài cổng có thể sinh chữ số (La Mã `III` → `3`) ⇒ chưa thấy chữ số thì tính lại ở luật cần cổng kế.
            if !rule.requiresDigit, hasDigit == false { hasDigit = nil }
        }
        return e
    }

    // MARK: - Regex Replacement Helper

    static func replaceMatches(in text: String, regex: NSRegularExpression, replacer: MatchReplacer) -> String {
        let nsString = text as NSString
        let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsString.length))
        guard !matches.isEmpty else { return text }

        // Cộng dồn một chiều vào một buffer. Bản cũ `replacingCharacters` cho **từng** match nên copy
        // lại toàn bộ chuỗi mỗi lần ⇒ O(M×N); đây là đường chung của hơn 30 điểm gọi trong pipeline.
        var result = ""
        result.reserveCapacity(nsString.length)
        var cursor = 0
        for match in matches {
            guard match.range.location >= cursor else { continue }
            if match.range.location > cursor {
                result += nsString.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
            }
            if let replacement = replacer(match, nsString) {
                result += replacement
            } else {
                result += nsString.substring(with: match.range)
            }
            cursor = match.range.location + match.range.length
        }
        if cursor < nsString.length {
            result += nsString.substring(from: cursor)
        }
        return result
    }

    // MARK: - Cleaners & Formatters

    static func cleanText(_ text: String) -> String {
        var e = text
        e = e.replacingOccurrences(of: "&", with: " và ")
        e = e.replacingOccurrences(of: "@", with: " a còng ")
        e = e.replacingOccurrences(of: "#", with: " thăng ")
        e = e.replacingOccurrences(of: "*", with: "")
        e = e.replacingOccurrences(of: "_", with: " ")
        e = e.replacingOccurrences(of: "~", with: "")
        e = e.replacingOccurrences(of: "`", with: "")
        e = e.replacingOccurrences(of: "^", with: "")
        e = VietnameseReadingRegex.url.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: "")
        e = VietnameseReadingRegex.www.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: "")
        // Không bao giờ khớp: `@` đã thành " a còng " ở trên. Hành vi cũ — đổi thứ tự là đổi tiếng NghiTTS / VieNeu.
        e = VietnameseReadingRegex.email.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: "")
        return e
    }

    static func normalizeQuotesAndDashes(_ text: String) -> String {
        var e = text
        e = VietnameseReadingRegex.doubleQuotes.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: "\"")
        e = VietnameseReadingRegex.singleQuotes.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: "'")
        e = VietnameseReadingRegex.dashes.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: "-")
        e = VietnameseReadingRegex.ellipsis.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: "...")
        e = e.replacingOccurrences(of: "…", with: "...")
        e = VietnameseReadingRegex.repeatedSentencePunctuation.stringByReplacingMatches(in: e, options: [], range: NSRange(location: 0, length: e.utf16.count), withTemplate: "$1")
        return e
    }

    static func formatNumbers(_ text: String) -> String {
        return replaceMatches(in: text, regex: VietnameseReadingRegex.thousandsSeparatedNumber) { match, ns in
            let val = ns.substring(with: match.range(at: 1))
            // "0.xxx" (vd 0.001) là thập phân, không phải ngăn cách nghìn → giữ nguyên dấu chấm.
            return val.split(separator: ".", maxSplits: 1).first.map(String.init) == "0" ? val : val.replacingOccurrences(of: ".", with: "")
        }
    }

    static func processPhoneNumbers(_ text: String) -> String {
        let phoneReplacer: MatchReplacer = { match, ns in
            let s = ns.substring(with: match.range)
            let digits = s.compactMap { char -> String? in
                guard let digit = Int(String(char)) else { return nil }
                return VietnameseNumberSpeller.spell(String(digit))
            }
            return digits.joined(separator: " ")
        }
        var e = replaceMatches(in: text, regex: VietnameseReadingRegex.phone0, replacer: phoneReplacer)
        e = replaceMatches(in: e, regex: VietnameseReadingRegex.phone84, replacer: phoneReplacer)
        return e
    }

    static func processDecimals(_ text: String) -> String {
        return replaceMatches(in: text, regex: VietnameseReadingRegex.decimal) { match, ns in
            let s = ns.substring(with: match.range(at: 1))
            let r = ns.substring(with: match.range(at: 2))
            // Phần thập phân đọc từng chữ số, giữ số 0 đầu (vd "001" → "không không một").
            return "\(VietnameseNumberSpeller.spell(s)) phẩy \(r.map { String($0) }.map { VietnameseNumberSpeller.spell(String($0)) }.joined(separator: " "))"
        }
    }

    static func processDigits(_ text: String) -> String {
        return replaceMatches(in: text, regex: VietnameseReadingRegex.digits) { match, ns in
            let n = ns.substring(with: match.range)
            // Số 0 đầu (vd "001") đọc từng chữ số; để ở đây, KHÔNG đụng `spell` (ngày/giờ giữ nguyên).
            return n.count > 1 && n.hasPrefix("0") ? n.map { String($0) }.map { VietnameseNumberSpeller.spell(String($0)) }.joined(separator: " ") : VietnameseNumberSpeller.spell(n)
        }
    }

    static func collapseWhitespace(_ text: String) -> String {
        let collapsed = PreprocessorRegex.whitespaceCollapse.stringByReplacingMatches(in: text, options: [], range: NSRange(location: 0, length: text.utf16.count), withTemplate: " ")
        return collapsed.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
