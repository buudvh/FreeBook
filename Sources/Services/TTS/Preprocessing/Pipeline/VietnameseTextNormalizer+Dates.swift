import Foundation

/// Khoảng năm, ngày tháng, giờ — dời nguyên văn từ `TextPreprocessor`. `processDates` cũ nay là bốn luật liền nhau
/// (`dateRanges` → `fullDates` → `monthYear` → `dayMonth`), cùng thứ tự các bước bên trong nó.
extension VietnameseTextNormalizer {
    static func processYearRanges(_ text: String) -> String {
        return replaceMatches(in: text, regex: VietnameseReadingRegex.yearRange) { match, ns in
            let s = ns.substring(with: match.range(at: 1))
            let r = ns.substring(with: match.range(at: 2))
            return "\(VietnameseNumberSpeller.spell(s)) đến \(VietnameseNumberSpeller.spell(r))"
        }
    }

    static func isValidDate(day: String, month: String, year: String? = nil) -> Bool {
        guard let d = Int(day), let m = Int(month) else { return false }
        if let yStr = year, let y = Int(yStr) {
            return d >= 1 && d <= 31 && m >= 1 && m <= 12 && y >= 1000 && y <= 9999
        }
        return d >= 1 && d <= 31 && m >= 1 && m <= 12
    }

    static func isValidMonth(month: String) -> Bool {
        guard let m = Int(month) else { return false }
        return m >= 1 && m <= 12
    }

    /// `ngày 5-7/8(/2020)`, `5-7/8(/2020)`, `3-5/2020`, ngày đủ gạch nối `5-8-2020`.
    static func processDateRanges(_ text: String) -> String {
        var e = text

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.dateRangeWithDayPrefix) { match, ns in
            let o = ns.substring(with: match.range(at: 1))
            let c = ns.substring(with: match.range(at: 2))
            let a = ns.substring(with: match.range(at: 3))
            let g = match.range(at: 4).location != NSNotFound ? ns.substring(with: match.range(at: 4)) : nil
            if isValidDate(day: o, month: a, year: g) && isValidDate(day: c, month: a, year: g) {
                var res = "ngày \(VietnameseNumberSpeller.spell(o)) đến \(VietnameseNumberSpeller.spell(c)) tháng \(VietnameseNumberSpeller.spell(a))"
                if let yearVal = g {
                    res += " năm \(VietnameseNumberSpeller.spell(yearVal))"
                }
                return res
            }
            return nil
        }

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.dateRange) { match, ns in
            let start = match.range.location
            let prefixLength = min(10, start)
            let prefixRange = NSRange(location: start - prefixLength, length: prefixLength)
            if prefixRange.location >= 0 {
                let prefix = ns.substring(with: prefixRange)
                if prefix.contains("ngày") || prefix.contains("đến") {
                    return nil
                }
            }

            let o = ns.substring(with: match.range(at: 1))
            let c = ns.substring(with: match.range(at: 2))
            let a = ns.substring(with: match.range(at: 3))
            let g = match.range(at: 4).location != NSNotFound ? ns.substring(with: match.range(at: 4)) : nil
            if isValidDate(day: o, month: a, year: g) && isValidDate(day: c, month: a, year: g) {
                var res = "\(VietnameseNumberSpeller.spell(o)) đến \(VietnameseNumberSpeller.spell(c)) tháng \(VietnameseNumberSpeller.spell(a))"
                if let yearVal = g {
                    res += " năm \(VietnameseNumberSpeller.spell(yearVal))"
                }
                return res
            }
            return nil
        }

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.monthRangeYear) { match, ns in
            let o = ns.substring(with: match.range(at: 2))
            let c = ns.substring(with: match.range(at: 3))
            let a = ns.substring(with: match.range(at: 4))
            if monthRangeIsDashedFullDate(match, ns) {
                // Ngày sai ⇒ giữ nguyên, không đọc thành khoảng tháng.
                guard isValidDate(day: o, month: c, year: a) else { return nil }
                let lead = leadingWord(match, ns, fallback: "ngày")
                return "\(lead) \(VietnameseNumberSpeller.spell(o)) tháng \(VietnameseNumberSpeller.spell(c)) năm \(VietnameseNumberSpeller.spell(a))"
            }
            if isValidMonth(month: o) && isValidMonth(month: c), let y = Int(a), y >= 1000 && y <= 9999 {
                let lead = leadingWord(match, ns, fallback: "tháng")
                return "\(lead) \(VietnameseNumberSpeller.spell(o)) đến tháng \(VietnameseNumberSpeller.spell(c)) năm \(VietnameseNumberSpeller.spell(a))"
            }
            return nil
        }

        return e
    }

    /// Khớp của `monthRangeYear` là **ngày đủ** viết gạch nối ("Ngày 5-8-2020", "5-8-2020") chứ không phải khoảng tháng
    /// ("tháng 3-5/2020", "3-5/2020", "5–8-2020"): nhóm 1 là chữ "ngày", hoặc không có nhóm 1 mà cả hai dấu nối đều là
    /// gạch ASCII `-` (gạch dài không tính — nhưng NghiTTS / VieNeu đã đổi gạch dài thành `-` ở `quotesAndDashes` trước
    /// luật này ⇒ chỉ vtts còn thấy "5–8-2020" là khoảng tháng). Trước đây "Ngày 5-8-2020" đọc "Ngày tháng năm đến tháng
    /// tám năm …". Đọc thẳng ở đây thay cho trả `nil` để `fullDate` lo: vtts để runtime đọc ngày đủ mà runtime chỉ hiểu `/`.
    private static func monthRangeIsDashedFullDate(_ match: NSTextCheckingResult, _ ns: NSString) -> Bool {
        let wordRange = match.range(at: 1)
        if wordRange.location != NSNotFound {
            return ["ngày", "Ngày", "NGÀY"].contains(ns.substring(with: wordRange))
        }
        return ns.substring(with: match.range).filter { $0 == "-" }.count == 2
    }

    /// `Sinh ngày 1/2/2000`, `1/2/2000`.
    static func processFullDates(_ text: String) -> String {
        var e = text

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.sinhDate) { match, ns in
            let o = ns.substring(with: match.range(at: 1))
            let c = ns.substring(with: match.range(at: 2))
            let a = ns.substring(with: match.range(at: 3))
            let g = ns.substring(with: match.range(at: 4))
            if isValidDate(day: c, month: a, year: g) {
                return "\(o) ngày \(VietnameseNumberSpeller.spell(c)) tháng \(VietnameseNumberSpeller.spell(a)) năm \(VietnameseNumberSpeller.spell(g))"
            }
            return nil
        }

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.fullDate) { match, ns in
            let lead = leadingWord(match, ns, fallback: "ngày")
            let o = ns.substring(with: match.range(at: 2))
            let c = ns.substring(with: match.range(at: 3))
            let a = ns.substring(with: match.range(at: 4))
            if isValidDate(day: o, month: c, year: a) {
                return "\(lead) \(VietnameseNumberSpeller.spell(o)) tháng \(VietnameseNumberSpeller.spell(c)) năm \(VietnameseNumberSpeller.spell(a))"
            }
            return nil
        }

        return e
    }

    /// Chữ "ngày" / "tháng" mà nhóm 1 của regex đã nuốt (giữ đúng hoa / thường của chữ gốc), không có thì `fallback`. Bản
    /// đọc mở đầu bằng chữ này thay cho việc luôn chèn thêm ⇒ "ngày 20/11/2026" không thành "ngày ngày …".
    private static func leadingWord(_ match: NSTextCheckingResult, _ ns: NSString, fallback: String) -> String {
        let range = match.range(at: 1)
        return range.location != NSNotFound ? ns.substring(with: range) : fallback
    }

    /// `8/1999`, `tháng 8/1999`.
    static func processMonthYear(_ text: String) -> String {
        return replaceMatches(in: text, regex: VietnameseReadingRegex.monthYear) { match, ns in
            let end = match.range.location + match.range.length
            if end < ns.length {
                let rest = ns.substring(from: end)
                if let firstChar = rest.first, firstChar.isLetter || firstChar.isNumber {
                    return nil
                }
            }
            let lead = leadingWord(match, ns, fallback: "tháng")
            let o = ns.substring(with: match.range(at: 2))
            let c = ns.substring(with: match.range(at: 3))
            if isValidMonth(month: o), let y = Int(c), y >= 1000 && y <= 9999 {
                return "\(lead) \(VietnameseNumberSpeller.spell(o)) năm \(VietnameseNumberSpeller.spell(c))"
            }
            return nil
        }
    }

    /// `5/8`, `5 tháng 8`, `tháng 8`, `ngày 5`.
    static func processDayMonth(_ text: String) -> String {
        var e = text

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.dayMonth) { match, ns in
            let o = ns.substring(with: match.range(at: 1))
            let c = ns.substring(with: match.range(at: 2))
            if isValidDate(day: o, month: c) {
                return "\(VietnameseNumberSpeller.spell(o)) tháng \(VietnameseNumberSpeller.spell(c))"
            }
            return nil
        }

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.dayMonthWord) { match, ns in
            let lead = leadingWord(match, ns, fallback: "ngày")
            let o = ns.substring(with: match.range(at: 2))
            let c = ns.substring(with: match.range(at: 3))
            if isValidDate(day: o, month: c) {
                return "\(lead) \(VietnameseNumberSpeller.spell(o)) tháng \(VietnameseNumberSpeller.spell(c))"
            }
            return nil
        }

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.monthOnly) { match, ns in
            let o = ns.substring(with: match.range(at: 1))
            if isValidMonth(month: o) {
                return "tháng \(VietnameseNumberSpeller.spell(o))"
            }
            return nil
        }

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.dayOnly) { match, ns in
            let o = ns.substring(with: match.range(at: 1))
            if let d = Int(o), d >= 1 && d <= 31 {
                return "ngày \(VietnameseNumberSpeller.spell(o))"
            }
            return nil
        }

        return e
    }

    static func processTime(_ text: String) -> String {
        var e = text

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.timeHms) { match, ns in
            let hr = ns.substring(with: match.range(at: 1))
            let min = ns.substring(with: match.range(at: 2))
            var replacement = "\(VietnameseNumberSpeller.spell(hr)) giờ"
            if match.range(at: 3).location != NSNotFound {
                let sec = ns.substring(with: match.range(at: 3))
                replacement += " \(VietnameseNumberSpeller.spell(min)) phút \(VietnameseNumberSpeller.spell(sec)) giây"
            } else {
                replacement += " \(VietnameseNumberSpeller.spell(min)) phút"
            }
            return replacement
        }

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.timeCompactHM) { match, ns in
            let hrStr = ns.substring(with: match.range(at: 1))
            let minStr = ns.substring(with: match.range(at: 2))
            if let hr = Int(hrStr), let min = Int(minStr), hr >= 0 && hr <= 23 && min >= 0 && min <= 59 {
                return "\(VietnameseNumberSpeller.spell(hrStr)) giờ \(VietnameseNumberSpeller.spell(minStr))"
            }
            return nil
        }

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.timeCompactH) { match, ns in
            let hrStr = ns.substring(with: match.range(at: 1))
            if let hr = Int(hrStr), hr >= 0 && hr <= 23 {
                return "\(VietnameseNumberSpeller.spell(hrStr)) giờ"
            }
            return nil
        }

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.timeHourMinute) { match, ns in
            let s = ns.substring(with: match.range(at: 1))
            let r = ns.substring(with: match.range(at: 2))
            return "\(VietnameseNumberSpeller.spell(s)) giờ \(VietnameseNumberSpeller.spell(r)) phút"
        }

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.timeHourOnly) { match, ns in
            let s = ns.substring(with: match.range(at: 1))
            return "\(VietnameseNumberSpeller.spell(s)) giờ"
        }

        return e
    }
}
