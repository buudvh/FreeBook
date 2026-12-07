import Foundation

/// Một luật đọc chữ / số tiếng Việt của bộ tiền xử lý TTS offline, có tên để từng trình đọc khai luật nào **runtime
/// của nó tự đọc** (`OfflineTTSTextProfile.runtimeReads`).
///
/// ## Thứ tự
/// `allCases` **là** thứ tự áp — đúng thứ tự `processVietnameseText` cũ: dọn ký hiệu → ngoặc / gạch → số (hàng nghìn,
/// khoảng đơn vị, khoảng năm, ngày, giờ, La Mã, tiền, %, điện thoại, thập phân, đơn vị, số thứ tự, số đếm) → gộp khoảng
/// trắng. Luật sau dựa vào việc luật trước đã đổi chữ số thành chữ (vd số thứ tự phải chạy trước số đếm), nên thêm luật
/// mới thì chèn đúng chỗ, đừng nối đuôi.
///
/// ## Opt-out
/// Luật mới **tự áp cho mọi trình đọc offline**. Trình đọc nào không muốn một luật (vì runtime của nó tự đọc) phải liệt
/// kê luật đó trong `runtimeReads` của profile kèm lý do — không có danh sách "luật được bật".
enum VietnameseReadingRule: String, CaseIterable, Sendable {
    /// `&` → "và", `@` → "a còng", `#` → "thăng", bỏ `* _ ~ \` ^`, bỏ URL / www. Email **không** bị bỏ: `@` đã thành
    /// "a còng" trước khi regex email chạy ("abc@gmail.com" đọc "abc a còng gmail.com") — hành vi cũ, giữ nguyên.
    case symbolsAndLinks
    /// Ngoặc kép / đơn về một kiểu, gạch dài → `-`, `…` → `...`, `!!!` → `!`.
    case quotesAndDashes
    /// `1.000.000` → `1000000` (giữ `0.001`).
    case thousandsSeparator
    /// `5-10km` → "5 đến 10 km", `3/4kg` → "3 phần 4 kg".
    case unitRangesAndRatios
    /// `1990-2000` → "một nghìn … đến hai nghìn".
    case yearRanges
    /// `ngày 5-7/8(/2020)`, `5-7/8`, `3-5/2020` (khoảng ngày / khoảng tháng), `5-8-2020` (ngày đủ gạch nối).
    case dateRanges
    /// `Sinh ngày 1/2/2000`, `1/2/2000` → "ngày … tháng … năm …".
    case fullDates
    /// `8/1999`, `tháng 8/1999` → "tháng tám năm …".
    case monthYear
    /// `5/8` → "năm tháng tám", `5 tháng 8`, `tháng 8`, `ngày 5`.
    case dayMonth
    /// `12:30(:15)`, `7h30`, `7h`, `7 giờ 30 phút`, `7 giờ`.
    case times
    /// Số La Mã ≤ 30 → chữ số Ả Rập (số đếm đọc tiếp ở `cardinals`).
    case romanNumerals
    /// `50.000đ`, `50000 VND`, `$5`, `5 USD`.
    case currency
    /// `5-10%`, `2,5%`, `5%`.
    case percentages
    /// `0912345678`, `+84912345678` → đọc từng chữ số.
    case phoneNumbers
    /// `3,14` / `3.14` → "ba phẩy một bốn".
    case decimals
    /// `5km`, `20 kg`, "hai mươi km".
    case units
    /// `thứ 1`, `hạng 4` → "thứ nhất", "hạng tư".
    case ordinals
    /// Mọi chữ số còn lại → số đếm (`001` đọc từng chữ số).
    case cardinals
    /// Gộp khoảng trắng liền nhau thành một dấu cách, cắt hai đầu.
    case whitespace

    /// Luật đọc số — chỉ chạy khi công tắc "Chuẩn hóa cách đọc số" bật. Ba luật dọn chữ luôn chạy.
    var isNumeric: Bool {
        switch self {
        case .symbolsAndLinks, .quotesAndDashes, .whitespace: return false
        default: return true
        }
    }

    /// Luật chỉ khớp được khi chữ có chữ số ⇒ bỏ qua cả lượt quét với đoạn văn xuôi không có số nào (trường hợp phổ biến
    /// nhất). La Mã và đơn vị không cần: La Mã là **chữ**, đơn vị có nhánh đọc số viết bằng chữ ("hai mươi km").
    var requiresDigit: Bool {
        switch self {
        case .symbolsAndLinks, .quotesAndDashes, .romanNumerals, .units, .whitespace: return false
        default: return true
        }
    }

    func apply(to text: String) -> String {
        switch self {
        case .symbolsAndLinks: return VietnameseTextNormalizer.cleanText(text)
        case .quotesAndDashes: return VietnameseTextNormalizer.normalizeQuotesAndDashes(text)
        case .thousandsSeparator: return VietnameseTextNormalizer.formatNumbers(text)
        case .unitRangesAndRatios: return VietnameseTextNormalizer.processUnitsRangeAndRatio(text)
        case .yearRanges: return VietnameseTextNormalizer.processYearRanges(text)
        case .dateRanges: return VietnameseTextNormalizer.processDateRanges(text)
        case .fullDates: return VietnameseTextNormalizer.processFullDates(text)
        case .monthYear: return VietnameseTextNormalizer.processMonthYear(text)
        case .dayMonth: return VietnameseTextNormalizer.processDayMonth(text)
        case .times: return VietnameseTextNormalizer.processTime(text)
        case .romanNumerals: return VietnameseTextNormalizer.processRomanNumerals(text)
        case .currency: return VietnameseTextNormalizer.processCurrency(text)
        case .percentages: return VietnameseTextNormalizer.processPercentages(text)
        case .phoneNumbers: return VietnameseTextNormalizer.processPhoneNumbers(text)
        case .decimals: return VietnameseTextNormalizer.processDecimals(text)
        case .units: return VietnameseTextNormalizer.processUnits(text)
        case .ordinals: return VietnameseOrdinalSpeller.apply(text)
        case .cardinals: return VietnameseTextNormalizer.processDigits(text)
        case .whitespace: return VietnameseTextNormalizer.collapseWhitespace(text)
        }
    }
}
