import Foundation

/// Giải thân phản hồi `fetch` của tiện ích thành chữ theo bảng mã (hợp đồng: `text()` / `html()` theo `charset` của
/// `Content-Type`, `text(charset)` / `html(charset)` theo tên script truyền).
///
/// - `text()` / `html()` (`decodeResponseBody`): header có `charset` mà app nhận ra ⇒ giải chặt theo đúng bảng mã đó.
///   Giải hỏng (trang khai sai, vd khai `utf-8` mà gửi GBK) hoặc header không có `charset` (trang Trung hay bỏ trống) ⇒
///   đoán như trước (`TextEncodingDecoder.decode`). Trước đây luôn đoán, bỏ qua header ⇒ trang Big5 / EUC-JP / EUC-KR /
///   Latin-1 dễ bị đọc nhầm thành GB18030.
/// - Khai bảng mã khác UTF-8 (GBK, Big5, Latin-1, CP125x…) mà thân là UTF-8 hợp lệ có byte ngoài ASCII ⇒ đọc UTF-8,
///   như bản đoán cũ (UTF-8 đứng đầu): JSON UTF-8 dưới header `charset=gbk` khai sai vẫn đúng chữ (GB18030 giải chặt
///   được cặp byte UTF-8 ⇒ ra chữ sai), máy chủ Java / Apache cũ mặc định khai `iso-8859-1`. Chữ GBK / Big5 / Latin-1
///   thật dài cỡ trang gần như không bao giờ là UTF-8 hợp lệ ⇒ mọi thân trước đây ra UTF-8 vẫn ra UTF-8. Khai UTF-16/32
///   ⇒ chỉ đọc UTF-8 khi thân không có byte 0 (chữ UTF-16/32 thật gần như luôn có).
/// - Khai bảng mã một byte (ISO-8859-*, windows-125x…) mà thân có byte ngoài ASCII, không phải UTF-8 ⇒ đoán như cũ:
///   giải chặt một byte không bao giờ hỏng nên không nhận ra trang GBK / Big5 khai `ISO-8859-1` (mặc định Tomcat / Java).
/// - `text(charset)` (`decodeLossy`): sai vài byte thì thay bằng ký tự hỏng (U+FFFD) thay vì trả rỗng cả bài; tên lạ ⇒
///   đoán như `text()`.
enum JSFetchBodyDecoder {
    /// Họ GBK giải bằng GB18030 (tập cha, như trình duyệt) — cùng bảng mà `+FetchBrowserFallback.encodeRaw` dùng để mã
    /// hoá lại trang của browser ẩn, nên `.text("gbk")` đọc ra đúng chữ ở cả hai đường.
    private static let gbkFamily: Set<String> = [
        "gbk", "gb2312", "gb18030", "x-gbk", "cp936", "ms936", "euc-cn", "euccn", "csgb2312"
    ]
    /// Tên mà bản cũ của `_nativeDecodeBase64` nhận nhưng `TextEncodingDecoder.option(forCharsetName:)` không có / hiểu
    /// khác: `utf-16` không BOM của bản cũ là `.utf16` (tự đọc BOM), `euc-tw` bản cũ giải như Big5.
    private static let legacyAliases: [String: String.Encoding] = [
        "utf-16": .utf16,
        "utf16": .utf16,
        "euc-tw": TextEncodingDecoder.cfEncoding(.big5),
        "euctw": TextEncodingDecoder.cfEncoding(.big5)
    ]
    /// Họ UTF-16/32: chỉ đọc lại thành UTF-8 khi thân không có byte 0 (`decodeResponseBody`).
    private static let wideUnicode: Set<String.Encoding> = [
        .utf16, .utf16LittleEndian, .utf16BigEndian, .utf32, .utf32LittleEndian, .utf32BigEndian
    ]

    /// Bảng mã theo tên kiểu IANA: họ GBK → tên cũ → bảng tên của app → bảng IANA của hệ thống. `nil` = không nhận ra.
    static func encoding(forCharsetName rawName: String) -> String.Encoding? {
        let name = rawName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
            .lowercased()
        guard !name.isEmpty else { return nil }
        if gbkFamily.contains(name) { return TextEncodingDecoder.cfEncoding(.GB_18030_2000) }
        if let legacy = legacyAliases[name] { return legacy }
        if let option = TextEncodingDecoder.option(forCharsetName: name) { return option.stringEncoding }
        let cfEncoding = CFStringConvertIANACharSetNameToEncoding(name as CFString)
        guard cfEncoding != kCFStringEncodingInvalidId else { return nil }
        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cfEncoding))
    }

    /// Thân phản hồi cho `text()` / `html()`. `declaredCharset` = `HTTPURLResponse.textEncodingName`.
    static func decodeResponseBody(_ data: Data, declaredCharset: String?) -> String {
        guard let declaredCharset, let resolved = encoding(forCharsetName: declaredCharset) else {
            return TextEncodingDecoder.decode(data)
        }
        let hasHighByte = data.contains(where: { $0 >= 0x80 })
        if wideUnicode.contains(resolved) {
            // Khai UTF-16/32 mà thân không có byte 0 và là UTF-8 hợp lệ ⇒ khai sai, đọc UTF-8.
            if !data.contains(0), let utf8 = String(data: data, encoding: .utf8) {
                return stripBOM(utf8)
            }
        } else if resolved != .utf8, hasHighByte, let utf8 = String(data: data, encoding: .utf8) {
            return stripBOM(utf8)
        }
        // Bảng mã một byte (ISO-8859-*, windows-125x, ASCII…) giải chặt không bao giờ hỏng ⇒ không nhận ra khai sai:
        // Tomcat / Java mặc định khai `ISO-8859-1` cho cả trang GBK / Big5. Thân có byte ngoài ASCII mà không phải UTF-8
        // ⇒ đoán như cũ (ra GB18030 như trước), không nhận Latin-1.
        if hasHighByte, isSingleByte(resolved) {
            return TextEncodingDecoder.decode(data)
        }
        if let text = String(data: data, encoding: resolved) {
            return stripBOM(text)
        }
        return TextEncodingDecoder.decode(data)
    }

    /// Bảng mã mỗi ký tự đúng một byte (ISO-8859-*, windows-125x, ASCII, VISCII, KOI8-R…).
    private static func isSingleByte(_ encoding: String.Encoding) -> Bool {
        let cfEncoding = CFStringConvertNSStringEncodingToEncoding(encoding.rawValue)
        return CFStringGetMaximumSizeForEncoding(1, cfEncoding) == 1
    }

    /// Thân phản hồi cho `text(charset)` / `html(charset)`: giải chặt, hỏng thì giải lossy theo đúng bảng mã đó.
    static func decodeLossy(_ data: Data, charsetName: String) -> String {
        guard let resolved = encoding(forCharsetName: charsetName) else {
            return TextEncodingDecoder.decode(data)
        }
        if let text = String(data: data, encoding: resolved) {
            return stripBOM(text)
        }
        if resolved == .utf8 {
            return stripBOM(String(decoding: data, as: UTF8.self))
        }
        var converted: NSString?
        _ = NSString.stringEncoding(
            for: data,
            encodingOptions: [
                .suggestedEncodingsKey: [NSNumber(value: resolved.rawValue)],
                .useOnlySuggestedEncodingsKey: true,
                .allowLossyKey: true
            ],
            convertedString: &converted,
            usedLossyConversion: nil
        )
        if let converted {
            return stripBOM(converted as String)
        }
        return stripBOM(String(decoding: data, as: UTF8.self))
    }

    /// Bỏ BOM ở đầu chữ (trình duyệt cũng bỏ khi giải mã).
    private static func stripBOM(_ text: String) -> String {
        TextEncodingDecoder.stripBOM(text) ?? text
    }
}
