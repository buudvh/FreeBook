import Foundation

/// Đơn vị đo (và khoảng / tỉ lệ có đơn vị) — dời nguyên văn từ `TextPreprocessor`.
extension VietnameseTextNormalizer {
    struct UnitPatternGroup {
        let numericRegex: NSRegularExpression
        let spelledRegex: NSRegularExpression
    }

    // Chuỗi số viết bằng chữ; dùng chung cho cả hai nhóm đơn vị.
    static let numberSpelledPattern = #"(?:(?:\b(?:một|hai|ba|bốn|năm|sáu|bảy|tám|chín|mười|không|trăm|nghìn|triệu|tỷ|lẻ|mốt|tư|lăm|phẩy)\b\s*)+)"#

    // Alternation của các đơn vị, nhánh dài xếp trước để "km/h" thắng "km" và "cm²" thắng "cm" —
    // đúng thứ tự "giảm dần theo độ dài" mà vòng lặp 51 đơn vị trước đây dựa vào.
    static func unitAlternation(where predicate: (String) -> Bool) -> String {
        let keys = unitExpansions.keys.filter(predicate).sorted { $0.count != $1.count ? $0.count > $1.count : $0 < $1 }
        return keys.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|")
    }

    static func makeUnitGroup(alternation: String, suffix: String) -> UnitPatternGroup {
        let numericPattern = #"(\d+)\s*("# + alternation + #")"# + suffix
        let spelledPattern = #"("# + numberSpelledPattern + #")\s*\b("# + alternation + #")\b"# + suffix
        return UnitPatternGroup(
            numericRegex: try! NSRegularExpression(pattern: numericPattern, options: [.caseInsensitive]),
            spelledRegex: try! NSRegularExpression(pattern: spelledPattern, options: [.caseInsensitive])
        )
    }

    // Đơn vị 1 ký tự: hai hậu tố lookahead chặt hơn, không cho chữ cái đứng ngay sau.
    static let singleCharUnitGroup = makeUnitGroup(alternation: unitAlternation(where: { $0.count == 1 }), suffix: #"(?!\s*[a-zA-Zà-ỹ])(?=\s*[^a-zA-Zà-ỹ]|$)"#)

    // Đơn vị nhiều ký tự: hậu tố chỉ cần ranh giới không phải \w.
    static let multiCharUnitGroup = makeUnitGroup(alternation: unitAlternation(where: { $0.count > 1 }), suffix: #"(?=\s|[^\w]|$)"#)

    static let units: [String] = [
        "m","cm","mm","km","dm","hm","dam","inch","kg","g","mg","t","tấn","yến","lạng","ml","l","lít",
        "m²","m2","km²","km2","ha","cm²","cm2","m³","m3","cm³","cm3","km³","km3","s","sec","min","h",
        "hr","hrs","km/h","kmh","m/s","ms","mm/h","cm/s","°C","°F","°K","°R","°Re","°Ro","°N","°D"
    ]
    static let currencies: [String] = ["đồng","VND","vnđ","đ","USD","$"]

    static let unitsPattern: String = {
        let all = Array(Set(units + currencies))
        let escaped = all.map { NSRegularExpression.escapedPattern(for: $0) }
        let sorted = escaped.sorted { $0.count > $1.count }
        return sorted.joined(separator: "|")
    }()

    static let unitsRangeRegex = try! NSRegularExpression(
        pattern: #"(\d+)\s*[-–—]\s*(\d+)\s*("# + unitsPattern + #")\b"#,
        options: [.caseInsensitive]
    )

    static let unitsRatioRegex = try! NSRegularExpression(
        pattern: #"(\d+)\s*[/:]\s*(\d+)\s*("# + unitsPattern + #")\b"#,
        options: [.caseInsensitive]
    )

    static func processUnitsRangeAndRatio(_ text: String) -> String {
        var e = text
        e = replaceMatches(in: e, regex: unitsRangeRegex) { match, ns in
            let i = ns.substring(with: match.range(at: 1))
            let l = ns.substring(with: match.range(at: 2))
            let h = ns.substring(with: match.range(at: 3))
            let p = h.lowercased() == "đ" ? "" : " "
            return "\(i) đến \(l)\(p)\(h)"
        }

        e = replaceMatches(in: e, regex: unitsRatioRegex) { match, ns in
            let i = ns.substring(with: match.range(at: 1))
            let l = ns.substring(with: match.range(at: 2))
            let h = ns.substring(with: match.range(at: 3))
            let p = h.lowercased() == "đ" ? "" : " "
            return "\(i) phần \(l)\(p)\(h)"
        }

        return e
    }

    static let unitExpansions: [String: String] = [
        "m": "mét", "cm": "xăng-ti-mét", "mm": "mi-li-mét", "km": "ki-lô-mét", "dm": "đề-xi-mét",
        "hm": "héc-tô-mét", "dam": "đề-ca-mét", "inch": "in", "kg": "ki-lô-gam", "g": "gam",
        "mg": "mi-li-gam", "t": "tấn", "tấn": "tấn", "yến": "yến", "lạng": "lạng", "ml": "mi-li-lít",
        "l": "lít", "lít": "lít", "m²": "mét vuông", "m2": "mét vuông", "km²": "ki-lô-mét vuông",
        "km2": "ki-lô-mét vuông", "ha": "héc-ta", "cm²": "xăng-ti-mét vuông", "cm2": "xăng-ti-mét vuông",
        "m³": "mét khối", "m3": "mét khối", "cm³": "xăng-ti-mét khối", "cm3": "xăng-ti-mét khối",
        "km³": "ki-lô-mét khối", "km3": "ki-lô-mét khối", "s": "giây", "sec": "giây", "min": "phút",
        "h": "giờ", "hr": "giờ", "hrs": "giờ", "km/h": "ki-lô-mét trên giờ", "kmh": "ki-lô-mét trên giờ",
        "m/s": "mét trên giây", "ms": "mét trên giây", "mm/h": "mi-li-mét trên giờ", "cm/s": "xăng-ti-mét trên giây",
        "°C": "độ C", "°F": "độ F", "°K": "độ K", "°R": "độ R", "°Re": "độ Re", "°Ro": "độ Ro",
        "°N": "độ N", "°D": "độ D"
    ]

    // Tra ngược đơn vị vừa khớp về bản đọc. Pattern bật `.caseInsensitive` nên "KM" hay "°c" cũng
    // phải tra được, mà khoá "°C" lại viết hoa nên không thể chỉ dùng `lowercased()`.
    static let unitExpansionsLowercased: [String: String] = {
        var map: [String: String] = [:]
        for (key, value) in unitExpansions {
            map[key.lowercased()] = value
        }
        return map
    }()

    static func unitExpansion(for matched: String) -> String? {
        return unitExpansions[matched] ?? unitExpansionsLowercased[matched.lowercased()]
    }

    // Tiền kiểm rẻ cho nhánh "spelled": tìm chuỗi con rẻ hơn nhiều so với chạy regex có quantifier
    // lồng trên toàn văn bản. Lỏng hơn regex thật (không xét ranh giới từ) nên không bỏ sót ca nào.
    static let spelledNumberProbes: [String] = [
        "một", "hai", "ba", "bốn", "năm", "sáu", "bảy", "tám", "chín", "mười",
        "không", "trăm", "nghìn", "triệu", "tỷ", "lẻ", "mốt", "tư", "lăm", "phẩy"
    ]

    static func containsSpelledNumber(_ text: String) -> Bool {
        return spelledNumberProbes.contains { text.range(of: $0, options: [.caseInsensitive]) != nil }
    }

    static func isWordCharacter(_ ns: NSString, at index: Int) -> Bool {
        let char = ns.substring(with: NSRange(location: index, length: 1))
        return VietnameseReadingRegex.wordChar.firstMatch(in: char, options: [], range: NSRange(location: 0, length: 1)) != nil
    }

    static func processUnits(_ text: String) -> String {
        // 51 đơn vị trước đây mỗi đơn vị một cặp regex ⇒ 102 lượt quét toàn văn bản mỗi lần gọi. Nay
        // gộp còn 4: nhóm nhiều ký tự chạy trước nhóm 1 ký tự để giữ nguyên thứ tự "dài trước, ngắn
        // sau" của vòng lặp cũ (nhờ đó "5m2" ra "5 mét vuông" chứ không phải "5 mét2").
        var e = text
        // Bản đọc do nhánh số Ả Rập sinh ra không chứa từ số đếm nào, nên chỉ cần soi một lần ở đây.
        let hasSpelledNumber = containsSpelledNumber(e)

        for group in [multiCharUnitGroup, singleCharUnitGroup] {
            e = replaceMatches(in: e, regex: group.numericRegex) { match, ns in
                guard let expansion = unitExpansion(for: ns.substring(with: match.range(at: 2))) else { return nil }
                return ns.substring(with: match.range(at: 1)) + " " + expansion
            }

            guard hasSpelledNumber else { continue }
            e = replaceMatches(in: e, regex: group.spelledRegex) { match, ns in
                guard let expansion = unitExpansion(for: ns.substring(with: match.range(at: 2))) else { return nil }
                let start = match.range.location
                let nextIndex = start + match.range.length

                if start > 0, isWordCharacter(ns, at: start - 1) { return nil }
                if nextIndex < ns.length, isWordCharacter(ns, at: nextIndex) { return nil }

                let spelled = ns.substring(with: match.range(at: 1))
                return spelled.trimmingCharacters(in: .whitespacesAndNewlines) + " " + expansion
            }
        }
        return e
    }
}
