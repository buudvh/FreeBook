import Foundation

/// Tiền tệ và phần trăm — dời nguyên văn từ `TextPreprocessor`.
extension VietnameseTextNormalizer {
    static func processCurrency(_ text: String) -> String {
        // Bốn vòng `firstMatch` cũ quét lại từ đầu chuỗi sau **mỗi** lần thay ⇒ O(k×N) và cũng là
        // dạng vòng dễ treo. `VietnameseNumberSpeller.spell` không bao giờ trả về chữ số nên bản
        // thay thế không thể khớp lại chính pattern — một lượt `matches` là đủ.
        // Dấu chấm chỉ có ở nhánh hàng nghìn của regex (`50.000đ` — vtts, xem `VietnameseReadingRegex.currencyVND`).
        let vndReplacer: MatchReplacer = { match, ns in
            let val = ns.substring(with: match.range(at: 1)).replacingOccurrences(of: ",", with: "").replacingOccurrences(of: ".", with: "")
            return "\(VietnameseNumberSpeller.spell(val)) đồng"
        }
        let dollarReplacer: MatchReplacer = { match, ns in
            let val = ns.substring(with: match.range(at: 1)).replacingOccurrences(of: ",", with: "").replacingOccurrences(of: ".", with: "")
            return "\(VietnameseNumberSpeller.spell(val)) đô la"
        }

        var e = replaceMatches(in: text, regex: VietnameseReadingRegex.currencyVND, replacer: vndReplacer)
        e = replaceMatches(in: e, regex: VietnameseReadingRegex.currencyD, replacer: vndReplacer)
        e = replaceMatches(in: e, regex: VietnameseReadingRegex.dollarPrefix, replacer: dollarReplacer)
        e = replaceMatches(in: e, regex: VietnameseReadingRegex.dollarSuffix, replacer: dollarReplacer)
        return e
    }

    static func processPercentages(_ text: String) -> String {
        // Cùng lý do như `processCurrency`: ba vòng `firstMatch` cũ thành ba lượt `matches`.
        var e = replaceMatches(in: text, regex: VietnameseReadingRegex.percentageRange) { match, ns in
            let s = ns.substring(with: match.range(at: 1))
            let r = ns.substring(with: match.range(at: 2))
            return "\(VietnameseNumberSpeller.spell(s)) đến \(VietnameseNumberSpeller.spell(r)) phần trăm"
        }

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.percentageDecimal) { match, ns in
            let s = ns.substring(with: match.range(at: 1))
            let r = ns.substring(with: match.range(at: 2))
            // Phần thập phân đọc từng chữ số, giữ số 0 đầu.
            return "\(VietnameseNumberSpeller.spell(s)) phẩy \(r.map { String($0) }.map { VietnameseNumberSpeller.spell(String($0)) }.joined(separator: " ")) phần trăm"
        }

        e = replaceMatches(in: e, regex: VietnameseReadingRegex.percentageSingle) { match, ns in
            let s = ns.substring(with: match.range(at: 1))
            return "\(VietnameseNumberSpeller.spell(s)) phần trăm"
        }

        return e
    }
}
