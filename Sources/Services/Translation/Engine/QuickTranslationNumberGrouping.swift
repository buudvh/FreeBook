import Foundation

/// Dấu ngăn hàng nghìn của số do token `<n>` in ra — **hiển thị khác nghe** (1.3.1249, anh Bửu: "Số dịch bằng luật rule
/// dịch nếu là số lớn khá khó nhìn do không có sự phân tách cụm số. Nhưng nếu làm phân tách thì sợ tts đọc không đúng",
/// rồi gạt dấu "." vì "có rule . mà" — rule của anh in "." làm dấu thập phân — và "tôi nghiêng về hiển thị khác nghe").
///
/// - Hiển thị: `grouped(_:)` chèn **U+202F** (dấu cách hẹp không ngắt dòng, kiểu SI) mỗi 3 chữ số cho số từ
///   `minimumDigits` chữ số: 一亿两千万 ⇒ "120 000 000", 两万四千年 ⇒ "24 000 năm". Số đến 4 chữ số giữ liền để năm không bị
///   tách (两千零二十年 ⇒ "2020 năm"). Không dùng "." / "," — lẫn với dấu thập phân / dấu câu.
/// - Nghe: `removingSeparators(from:)` bỏ U+202F nằm **giữa hai chữ số** — gọi đầu `TTSReplacementManager.applyReplacements`
///   (mọi giọng đọc nhận chữ chunk qua đó) ⇒ giọng nhận "120000000" y như trước 1.3.1249. Phải bỏ **trước**
///   `TTSNumberSeparatorMode` (nó coi `\s` giữa hai số là chỗ ngắt cụm ⇒ "120, 000, 000"). Highlight tính trên chữ hiển thị
///   nên không lệch. Bộ chia chunk TTS không cắt ở ký tự này (`TTSParagraphBuilder`).
///
/// Chỉ số `<n>` đổi từ chữ Hán có bậc (kể cả từng số của dạng liệt kê "10 000, 20 000"); chữ số Ả Rập có sẵn trong chữ gốc
/// và số đọc từng chữ số (`二〇二〇`) giữ nguyên văn.
public enum QuickTranslationNumberGrouping {
    /// U+202F NARROW NO-BREAK SPACE.
    public static let separator: Character = "\u{202F}"
    /// Số chữ số tối thiểu để ngăn (10 000 trở lên).
    static let minimumDigits = 5

    /// `digits` toàn chữ số ASCII (không dấu, không số 0 dẫn đầu — kết quả `String(Int)`), từ `minimumDigits` chữ số ⇒ ngăn
    /// mỗi 3 chữ số tính từ phải; chuỗi khác trả nguyên.
    public static func grouped(_ digits: String) -> String {
        guard digits.count >= minimumDigits, digits.allSatisfy(isASCIIDigit) else { return digits }
        var result = ""
        result.reserveCapacity(digits.utf8.count + digits.count / 3 * 3)
        for (index, char) in digits.enumerated() {
            if index > 0, (digits.count - index) % 3 == 0 { result.append(separator) }
            result.append(char)
        }
        return result
    }

    /// Bỏ dấu ngăn nằm giữa hai chữ số ASCII (chữ cho giọng đọc); dấu ở chỗ khác giữ nguyên.
    public static func removingSeparators(from text: String) -> String {
        guard text.contains(separator) else { return text }
        let chars = Array(text)
        var result = ""
        result.reserveCapacity(text.utf8.count)
        for index in chars.indices {
            if chars[index] == separator, index > 0, index + 1 < chars.count,
               isASCIIDigit(chars[index - 1]), isASCIIDigit(chars[index + 1]) {
                continue
            }
            result.append(chars[index])
        }
        return result
    }

    private static func isASCIIDigit(_ char: Character) -> Bool {
        char.isASCII && char.isWholeNumber
    }
}
