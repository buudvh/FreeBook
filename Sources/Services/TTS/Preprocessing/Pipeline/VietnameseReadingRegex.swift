import Foundation

/// Regex của bộ đọc chữ / số tiếng Việt (`VietnameseTextNormalizer`) — dời nguyên văn từ `PreprocessorRegex` của
/// `TextPreprocessor.swift`. Các mẫu còn dùng chung với bộ phiên âm (`token`, `romaji*`, `emoji`,
/// `allowedChars`, `whitespaceCollapse`) vẫn ở `PreprocessorRegex`.
enum VietnameseReadingRegex {
    static let url = try! NSRegularExpression(pattern: #"https?://\S+"#, options: [])
    static let www = try! NSRegularExpression(pattern: #"www\.\S+"#, options: [])
    static let email = try! NSRegularExpression(pattern: #"\S+@\S+\.\S+"#, options: [])

    static let doubleQuotes = try! NSRegularExpression(pattern: #"[\"“”„‟«»＂″]"#, options: [])
    static let singleQuotes = try! NSRegularExpression(pattern: #"['’‘‚‛＇‹›]"#, options: [])
    static let dashes = try! NSRegularExpression(pattern: #"[–—−]"#, options: [])
    static let ellipsis = try! NSRegularExpression(pattern: #"\.{3,}"#, options: [])
    static let repeatedSentencePunctuation = try! NSRegularExpression(pattern: #"([!?.])\1+"#, options: [])

    static let thousandsSeparatedNumber = try! NSRegularExpression(pattern: #"(\d{1,3}(?:\.\d{3})+)(?=\s|$|[^\d.,])"#, options: [])

    static let yearRange = try! NSRegularExpression(pattern: #"(\d{4})\s*[-–—]\s*(\d{4})"#, options: [])
    static let dateRangeWithDayPrefix = try! NSRegularExpression(pattern: #"ngày\s+(\d{1,2})\s*[-–—]\s*(\d{1,2})\s*[/-]\s*(\d{1,2})(?:\s*[/-]\s*(\d{4}))?"#, options: [])
    static let dateRange = try! NSRegularExpression(pattern: #"(\d{1,2})\s*[-–—]\s*(\d{1,2})\s*[/-]\s*(\d{1,2})(?:\s*[/-]\s*(\d{4}))?"#, options: [])
    // `monthRangeYear`, `fullDate`, `monthYear`, `dayMonthWord` có nhóm 1 tuỳ chọn nuốt chữ "ngày" / "tháng" đứng ngay trước
    // (ba kiểu hoa / thường viết rõ thay cho `(?i)` để bản Kotlin chép y được) vì bản đọc luôn mở đầu bằng chữ đó: không
    // nuốt thì "ngày 20/11/2026" đọc "ngày ngày hai mươi …", "tháng 3-5/2020" đọc "tháng tháng ba …". Bản đọc dùng lại đúng
    // chữ đã bắt (giữ hoa / thường), không bắt được thì dùng chữ thường. `(?<!\p{L})`: chữ đó phải là một từ riêng.
    // `monthRangeYear` bắt cả "ngày": "Ngày 5-8-2020" là ngày đủ viết gạch nối chứ không phải khoảng tháng (xem
    // `monthRangeIsDashedFullDate`) — luật này chạy trước `fullDate` nên phải tự đọc ra ngày đủ.
    static let monthRangeYear = try! NSRegularExpression(pattern: #"(?:(?<!\p{L})(tháng|Tháng|THÁNG|ngày|Ngày|NGÀY)\s+)?(\d{1,2})\s*[-–—]\s*(\d{1,2})\s*[/-]\s*(\d{4})"#, options: [])
    static let sinhDate = try! NSRegularExpression(pattern: #"(Sinh|sinh)\s+ngày\s+(\d{1,2})[/-](\d{1,2})[/-](\d{4})"#, options: [])
    static let fullDate = try! NSRegularExpression(pattern: #"(?:(?<!\p{L})(ngày|Ngày|NGÀY)\s+)?(\d{1,2})[/-](\d{1,2})[/-](\d{4})"#, options: [])
    /// `(?<![\d/])`: không cắt đuôi "11/2002" của ngày đủ "3/11/2002" — vtts để runtime tự đọc ngày đủ (`fullDates` trong
    /// `runtimeReads`) nên luật này có thể chạy khi ngày đủ còn nguyên. NghiTTS / VieNeu chạy `fullDates` trước nên chỉ
    /// khác ở ngày sai ("32/8/1999" trước đọc "32/tháng tám năm …").
    static let monthYear = try! NSRegularExpression(pattern: #"(?<![\d/])(?:(?<!\p{L})(tháng|Tháng|THÁNG)\s+)?(\d{1,2})\s*[/-]\s*(\d{4})(?![\/-]\d)"#, options: [])
    static let dayMonth = try! NSRegularExpression(pattern: #"(\d{1,2})\s*[/-]\s*(\d{1,2})(?![\/-]\d)(?!\d+\s*%)"#, options: [])
    static let dayMonthWord = try! NSRegularExpression(pattern: #"(?:(?<!\p{L})(ngày|Ngày|NGÀY)\s+)?(\d+)\s*tháng\s*(\d+)"#, options: [])
    static let monthOnly = try! NSRegularExpression(pattern: #"tháng\s*(\d+)"#, options: [])
    static let dayOnly = try! NSRegularExpression(pattern: #"ngày\s*(\d+)"#, options: [])
    static let timeHms = try! NSRegularExpression(pattern: #"(\d{1,2}):(\d{2})(?::(\d{2}))?"#, options: [])
    static let timeCompactHM = try! NSRegularExpression(pattern: #"(\d{1,2})h(\d{2})(?![a-zà-ỹ])"#, options: [.caseInsensitive])
    static let timeCompactH = try! NSRegularExpression(pattern: #"(\d{1,2})h(?![a-zà-ỹ\d])"#, options: [.caseInsensitive])
    static let timeHourMinute = try! NSRegularExpression(pattern: #"(\d+)\s*giờ\s*(\d+)\s*phút"#, options: [])
    static let timeHourOnly = try! NSRegularExpression(pattern: #"(\d+)\s*giờ(?!\s*\d)"#, options: [])

    static let romanChars = try! NSRegularExpression(pattern: #"^[IVXLCDM]+$"#, options: [])
    static let romanInvalidRepeat = try! NSRegularExpression(pattern: #"([IVXLCD])\1{3,}|VV|LL|DD"#, options: [])
    static let romanWordBoundary = try! NSRegularExpression(pattern: #"[\wà-ỹ]"#, options: [.caseInsensitive])
    static let romanNumerals = try! NSRegularExpression(pattern: #"(^|[\s\W])([IVXLCDMivxlcdm]+)(?=[\s\W]|$)"#, options: [])
    /// Số La Mã **một chữ** (I, V, X) chỉ khi đứng ngay sau chữ báo thứ tự (không phân biệt hoa thường; bản thân chữ số
    /// phải viết hoa). Thử bằng Python trước khi đưa vào (cùng chuỗi regex): "I am", "tia X", "chữ V" giữ nguyên.
    static let romanSingleAfterOrdinalWord = try! NSRegularExpression(
        pattern: #"(?i:\b(chương|hồi|quyển|phần|tập|kỳ|kì|khoá|khóa|bài|mục|điều|thế\s+kỷ|thế\s+kỉ|thế\s+chiến|vol\.?))(\s+)([IVX])(?=[\s\W]|$)"#,
        options: []
    )

    /// Số tiền nhận cả dạng có dấu chấm hàng nghìn (`50.000đ`): vtts để runtime tự đọc hàng nghìn (`thousandsSeparator` trong
    /// `runtimeReads`) nên dấu chấm còn nguyên khi tới luật tiền. NghiTTS / VieNeu đã bỏ dấu chấm ở luật hàng nghìn trước đó
    /// ⇒ không đổi (trừ "0.001đ", vốn đọc dở).
    static let currencyVND = try! NSRegularExpression(pattern: #"(\d{1,3}(?:\.\d{3})+|\d+(?:,\d+)?)\s*(?:đồng|VND|vnđ)\b"#, options: [.caseInsensitive])
    static let currencyD = try! NSRegularExpression(pattern: #"(\d{1,3}(?:\.\d{3})+|\d+(?:,\d+)?)[đđ](?![a-zà-ỹ])"#, options: [.caseInsensitive])
    static let dollarPrefix = try! NSRegularExpression(pattern: #"\$\s*(\d{1,3}(?:\.\d{3})+|\d+(?:,\d+)?)"#, options: [])
    static let dollarSuffix = try! NSRegularExpression(pattern: #"(\d{1,3}(?:\.\d{3})+|\d+(?:,\d+)?)\s*(?:USD|\$)"#, options: [.caseInsensitive])

    static let percentageRange = try! NSRegularExpression(pattern: #"(\d+)\s*[-–—]\s*(\d+)\s*%"#, options: [])
    static let percentageDecimal = try! NSRegularExpression(pattern: #"(\d+)[.,](\d+)\s*%"#, options: [])
    static let percentageSingle = try! NSRegularExpression(pattern: #"(\d+)\s*%"#, options: [])

    static let phone0 = try! NSRegularExpression(pattern: #"0\d{9,10}"#, options: [])
    static let phone84 = try! NSRegularExpression(pattern: #"\+84\d{9,10}"#, options: [])

    static let decimal = try! NSRegularExpression(pattern: #"(\d+)[.,](\d+)(?=\s|$|[^\d.,])"#, options: [])
    static let digits = try! NSRegularExpression(pattern: #"\b\d+\b"#, options: [])

    static let wordChar = try! NSRegularExpression(pattern: #"[a-zA-Zà-ỹ]"#, options: [])
}
