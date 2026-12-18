import Foundation

/// Bước mã hoá cuối của ViPocket trong `OfflineTTSTextPipeline` (profile `.viPocket`,
/// `Encoding.viPocketText`) — bù phần `normalize_text.ts` của frontend gốc mà luật đọc tiếng Việt
/// chung chưa có, và gỡ chỗ pipeline sinh chữ mà tokenizer ViPocket nuốt mất:
///
/// - Đơn vị công nghệ `TB/GB/MB/KB`, `GHz/MHz/kHz/Hz`, `ms` sau số ⇒ cách đọc tiếng Việt
///   (bảng đơn vị chung không có các đơn vị này; để nguyên thì frontend đánh vần từng chữ).
/// - `50k` ⇒ "50 nghìn" (tiền / số lượng kiểu mạng xã hội).
/// - Phiên bản `3.12` / `v3.2` ⇒ "3 chấm 12" thay vì thập phân "ba phẩy một hai" — chỉ khi đứng sau
///   chữ cái / `v` / từ khoá phiên bản, tránh đụng số thập phân thật.
/// - `C++` / `C#` / `F#` ⇒ "C cộng cộng" / "C thăng" / "F thăng"; bỏ sound-tag `[...]`.
/// - Gấp macron `ā ī ū ē ō` về ASCII như VieNeu (`VieNeuJapanesePreprocessor.foldMacrons`): vocab /
///   từ điển ViPocket không có các ký tự này, để nguyên là token bị bỏ ("Mangekyō" mất đuôi).
/// - Gạch nối giữa các âm tiết Việt ("ki-lô-mét" do luật đơn vị sinh) ⇒ khoảng trắng: tokenizer
///   frontend giữ nguyên một token có gạch nối, tra từ điển không có, bộ tách từ ghép chỉ tách
///   được từ con tiếng Anh ⇒ cả token bị bỏ. Gạch nối trong từ tiếng Anh ("fine-tuning") giữ nguyên.
///
/// Chạy **sau** mọi luật đọc số chung nên số ở đây đã thành chữ ở đa số trường hợp; các mẫu dưới
/// khớp cả dạng còn chữ số (công tắc "Chuẩn hóa cách đọc số" tắt) lẫn dạng đã đọc.
enum ViPocketTextEncoding {
    static func encode(_ text: String) -> String {
        var result = VieNeuJapanesePreprocessor.foldMacrons(text)
        result = replace(result, pattern: "\\[[^\\]]{0,40}\\]", template: " ")
        result = replace(result, pattern: "\\bC\\+\\+", template: "C cộng cộng")
        result = replace(result, pattern: "\\bC#", template: "C thăng")
        result = replace(result, pattern: "\\bF#", template: "F thăng")
        result = encodeVersions(result)
        result = encodeTechUnits(result)
        result = encodeKMoney(result)
        result = splitVietnameseHyphens(result)
        return result
    }

    // MARK: - Phiên bản

    private static func encodeVersions(_ text: String) -> String {
        var result = text
        // "Python 3.12", "version 1.2.3", "v3.2" ⇒ đọc dấu chấm là "chấm".
        result = replace(
            result,
            pattern: "(?i)\\b(python|version|ver|v)\\s*(\\d+(?:\\.\\d+)+)",
            template: "$1 $2"
        )
        // Sau bước trên, mọi dãy số.dấu.số còn lại mà phía trước là chữ cái thì là phiên bản.
        return replaceMatches(result, pattern: "([A-Za-zÀ-ỹ]\\s)(\\d+(?:\\.\\d+)+)") { match in
            guard let space = match.firstIndex(of: " ") else { return match }
            let head = match[...space]
            let version = match[match.index(after: space)...]
            return head + version.replacingOccurrences(of: ".", with: " chấm ")
        }
    }

    // MARK: - Đơn vị công nghệ / tiền k

    private static let techUnits: [(String, String)] = [
        ("TB", "tê-ra-bai"), ("GB", "ghi-ga-bai"), ("MB", "mê-ga-bai"),
        ("KB", "ki-lô-bai"), ("GHz", "ghi-ga-héc"), ("MHz", "mê-ga-héc"),
        ("kHz", "ki-lô-héc"), ("Hz", "héc"), ("ms", "mi-li-giây")
    ]

    private static func encodeTechUnits(_ text: String) -> String {
        var result = text
        for (unit, reading) in techUnits {
            result = replace(
                result,
                pattern: "(\\d)\\s*\(unit)\\b",
                template: "$1 \(reading)"
            )
            // Dạng số đã thành chữ: "năm GB" — chỉ khi đứng sau từ số tiếng Việt thường gặp.
            result = replace(
                result,
                pattern: "(?i)(không|một|hai|ba|bốn|năm|sáu|bảy|tám|chín|mười|mươi|trăm|nghìn|triệu|tỷ)\\s+\(unit)\\b",
                template: "$1 \(reading)"
            )
        }
        return result
    }

    private static func encodeKMoney(_ text: String) -> String {
        replace(text, pattern: "(\\d)\\s*[kK]\\b", template: "$1 nghìn")
    }

    // MARK: - Gạch nối âm tiết Việt

    /// `-` giữa hai phía đều có dấu tiếng Việt (hoặc phía sau là âm tiết Việt có dấu) ⇒ khoảng trắng.
    private static func splitVietnameseHyphens(_ text: String) -> String {
        replaceMatches(text, pattern: "[\\p{L}]+-[\\p{L}]+(?:-[\\p{L}]+)*") { word in
            let hasVietnamese = word.unicodeScalars.contains { $0.value >= 128 }
            return hasVietnamese ? word.replacingOccurrences(of: "-", with: " ") : word
        }
    }

    // MARK: - Regex

    private static func replace(_ text: String, pattern: String, template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        return regex.stringByReplacingMatches(
            in: text,
            range: NSRange(location: 0, length: (text as NSString).length),
            withTemplate: template
        )
    }

    private static func replaceMatches(
        _ text: String,
        pattern: String,
        transform: (String) -> String
    ) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let nsText = text as NSString
        var result = ""
        var cursor = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: nsText.length)) {
            result += nsText.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
            result += transform(nsText.substring(with: match.range))
            cursor = match.range.location + match.range.length
        }
        result += nsText.substring(from: cursor)
        return result
    }
}
