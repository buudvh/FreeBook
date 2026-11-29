import Foundation

/// Số La Mã — dời nguyên văn từ `TextPreprocessor`.
extension VietnameseTextNormalizer {
    static func romanToInt(_ roman: String) -> Int? {
        let a = roman.uppercased()
        let g: [Character: Int] = ["I": 1, "V": 5, "X": 10, "L": 50, "C": 100, "D": 500, "M": 1000]
        for char in a {
            if g[char] == nil { return nil }
        }
        var i = 0
        var l = 0
        let chars = Array(a)
        while l < chars.count {
            guard let h = g[chars[l]] else { return nil }
            let m = l + 1 < chars.count ? (g[chars[l+1]] ?? 0) : 0
            if h < m {
                let allowed: [Character: [Character]] = ["I": ["V", "X"], "X": ["L", "C"], "C": ["D", "M"]]
                guard let list = allowed[chars[l]], list.contains(chars[l+1]) else { return nil }
                i += m - h
                l += 2
            } else {
                i += h
                l += 1
            }
        }
        return i
    }

    static func isValidRoman(_ roman: String) -> Bool {
        let a = roman.uppercased()
        if a.isEmpty { return false }

        if VietnameseReadingRegex.romanChars.firstMatch(in: a, options: [], range: NSRange(location: 0, length: a.utf16.count)) == nil {
            return false
        }

        if VietnameseReadingRegex.romanInvalidRepeat.firstMatch(in: a, options: [], range: NSRange(location: 0, length: a.utf16.count)) != nil {
            return false
        }

        let g: [Character: Int] = ["I": 1, "V": 5, "X": 10, "L": 50, "C": 100, "D": 500, "M": 1000]
        let chars = Array(a)
        for i in 0..<chars.count-1 {
            guard let m = g[chars[i]], let p = g[chars[i+1]] else { return false }
            if m < p {
                let allowed: [Character: [Character]] = ["I": ["V", "X"], "X": ["L", "C"], "C": ["D", "M"]]
                guard let list = allowed[chars[i]], list.contains(chars[i+1]) else { return false }
            }
        }

        guard let val = romanToInt(roman) else { return false }
        return val > 0
    }

    /// Số La Mã → chữ số Ả Rập (số đếm đọc ở luật `cardinals`).
    ///
    /// - **Nhiều chữ** (II, IV, XII, XXI…): đổi ở mọi chỗ như trước — viết hoa, hợp lệ, ≤ 30.
    /// - **Một chữ** (I, V, X): chỉ khi đứng ngay sau chữ báo thứ tự (Chương, Hồi, Quyển, Phần, Tập, Kỳ / Kì, Khoá / Khóa,
    ///   Bài, Mục, Điều, Thế kỷ / kỉ, Thế chiến, Vol) — `romanSingleAfterOrdinalWord`. Trước đây mọi I / V / X đứng riêng
    ///   đều đổi: "I am" → "một am", "tia X" → "tia mười", "chữ V" → "chữ năm", "S.H.I.E.L.D" → "S.H.1.E.L.D".
    ///   L, C, D, M một chữ vốn đã không đổi (vượt 30).
    static func processRomanNumerals(_ text: String, unlimited: Bool = false) -> String {
        let multiLetter = replaceMatches(in: text, regex: VietnameseReadingRegex.romanNumerals) { match, ns in
            let prefix = ns.substring(with: match.range(at: 1))
            let roman = ns.substring(with: match.range(at: 2))

            if !prefix.isEmpty && VietnameseReadingRegex.romanWordBoundary.firstMatch(in: prefix, options: [], range: NSRange(location: 0, length: prefix.utf16.count)) != nil {
                return nil
            }

            // Một chữ: chỉ đổi khi có chữ báo thứ tự đứng trước (lượt dưới).
            if roman.count < 2 {
                return nil
            }

            if roman != roman.uppercased() || !isValidRoman(roman) {
                return nil
            }

            guard let val = romanToInt(roman) else { return nil }
            if !unlimited && (val < 1 || val > 30) {
                return nil
            }

            return prefix + String(val)
        }

        return replaceMatches(in: multiLetter, regex: VietnameseReadingRegex.romanSingleAfterOrdinalWord) { match, ns in
            let label = ns.substring(with: match.range(at: 1))
            let spacing = ns.substring(with: match.range(at: 2))
            guard let val = romanToInt(ns.substring(with: match.range(at: 3))) else { return nil }
            return label + spacing + String(val)
        }
    }
}
