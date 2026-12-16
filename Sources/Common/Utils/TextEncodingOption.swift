import Foundation

/// Bảng mã giải mã có thể chọn thủ công cho file TXT.
/// `allCases` giữ đúng thứ tự ưu tiên của quá trình auto-detect: UTF-8/BOM trước,
/// kế tiếp là các mã đa byte (CJK) vì chúng fail khi gặp chuỗi byte không hợp lệ,
/// cuối cùng là mã đơn byte (thường không bao giờ fail) để tránh nuốt nhầm file
/// tiếng Trung thành Latin-1/CP125x.
enum TextEncodingOption: String, CaseIterable, Identifiable {
    case utf8
    case utf16LE
    case utf16BE
    case utf32LE
    case utf32
    case utf32BE
    case gb18030
    case gbk
    case big5HKSCS
    case big5
    case eucJP
    case windowsVietnamese
    case viscii
    case isoLatin1
    case windows1250
    case windows1251
    case windows1252
    case windows1253
    case windows1254
    case ascii

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .utf8: return "UTF-8"
        case .utf16LE: return "UTF-16 LE"
        case .utf16BE: return "UTF-16 BE"
        case .utf32LE: return "UTF-32 LE"
        case .utf32: return "UTF-32 (BOM)"
        case .utf32BE: return "UTF-32 BE"
        case .gb18030: return "GB18030"
        case .gbk: return "GBK"
        case .big5HKSCS: return "Big5-HKSCS"
        case .big5: return "Big5"
        case .eucJP: return "EUC-JP"
        case .windowsVietnamese: return "Windows Vietnamese (CP1258)"
        case .viscii: return "VISCII (TCVN3)"
        case .isoLatin1: return "ISO-8859-1 (Latin-1)"
        case .windows1250: return "Windows-1250"
        case .windows1251: return "Windows-1251"
        case .windows1252: return "Windows-1252"
        case .windows1253: return "Windows-1253"
        case .windows1254: return "Windows-1254"
        case .ascii: return "ASCII"
        }
    }

    /// `String.Encoding` của bảng mã — dùng chung cho `decode` và bộ giải thân phản hồi `fetch` của tiện ích
    /// (`JSFetchBodyDecoder`).
    var stringEncoding: String.Encoding {
        switch self {
        case .utf8: return .utf8
        case .utf16LE: return .utf16LittleEndian
        case .utf16BE: return .utf16BigEndian
        case .utf32LE: return .utf32LittleEndian
        case .utf32: return .utf32
        case .utf32BE: return .utf32BigEndian
        case .gb18030: return TextEncodingDecoder.cfEncoding(.GB_18030_2000)
        case .gbk: return TextEncodingDecoder.cfEncoding(.GBK_95)
        case .big5HKSCS: return TextEncodingDecoder.cfEncoding(.big5_HKSCS_1999)
        case .big5: return TextEncodingDecoder.cfEncoding(.big5)
        case .eucJP: return .japaneseEUC
        case .windowsVietnamese: return TextEncodingDecoder.cfEncoding(.windowsVietnamese)
        case .viscii: return TextEncodingDecoder.cfEncoding(.VISCII)
        case .isoLatin1: return .isoLatin1
        case .windows1250: return .windowsCP1250
        case .windows1251: return .windowsCP1251
        case .windows1252: return .windowsCP1252
        case .windows1253: return .windowsCP1253
        case .windows1254: return .windowsCP1254
        case .ascii: return .ascii
        }
    }

    /// Giải mã `Data` bằng đúng bảng mã này. Trả về `nil` nếu không hợp lệ.
    func decode(_ data: Data) -> String? {
        let text = String(data: data, encoding: stringEncoding)
        switch self {
        case .utf16LE, .utf16BE, .utf32LE, .utf32, .utf32BE:
            return TextEncodingDecoder.stripBOM(text)
        default:
            return text
        }
    }
}
