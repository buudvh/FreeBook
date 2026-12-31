import Foundation

/// Từ điển phiên âm của **một** trình đọc offline, theo cách nhìn của `OfflineTTSTextPipeline` (bước 2: tra trên chữ gốc).
/// Mỗi trình đọc một bản vì kho, công tắc và khoá chuẩn hoá khác nhau:
///
/// | Bản | Kho | Khoá |
/// |---|---|---|
/// | `NghiTTSPhoneticLexicon` | `TextPreprocessor.wordMap` | hạ chữ thường, thử thêm bản gấp dấu |
/// | `VieNeuPhoneticLexicon` | `VieNeuJapaneseDictionary` | gấp dấu + hạ chữ thường |
/// | `VttsPhoneticLexicon` | `VttsPhoneticDictionary` | hạ chữ thường + NFC, **giữ dấu** |
/// | `ViPocketPhoneticLexicon` | `ViPocketPhoneticDictionary` | hạ chữ thường + NFC, **giữ dấu** |
/// | `DongLaoPhoneticLexicon` | `DongLaoPhoneticDictionary` | hạ chữ thường + NFC, **giữ dấu** |
/// | `VietTinyPhoneticLexicon` | `VietTinyPhoneticDictionary` | hạ chữ thường + NFC, **giữ dấu** |
///
/// Bảng được **chụp một lần** mỗi lượt gọi pipeline (`snapshot`) — tra từng token qua actor sẽ tốn một lượt nhảy actor cho
/// mỗi token. Trình đọc mới: viết một bản, thêm một case vào `OfflineTTSTextProfile.DictionaryKind`.
protocol OfflineTTSPhoneticLexicon: Sendable {
    /// Công tắc "Áp dụng từ điển phiên âm" của trình đọc.
    static var isEnabled: Bool { get }
    /// Chụp cả bảng.
    static func snapshot() async -> Self
    /// Bảng đã chụp, khoá đã chuẩn hoá theo kiểu của kho.
    var entries: [String: String] { get }
    /// Cách đọc của một từ (token **từ** của `TTSReplacementTokenizer`); `nil` khi không có mục.
    func reading(of word: String) -> String?
}

extension OfflineTTSTextProfile.DictionaryKind {
    var isEnabled: Bool {
        switch self {
        case .nghiTTS: return NghiTTSPhoneticLexicon.isEnabled
        case .vieNeu: return VieNeuPhoneticLexicon.isEnabled
        case .vtts: return VttsPhoneticLexicon.isEnabled
        case .viPocket: return ViPocketPhoneticLexicon.isEnabled
        case .dongLao: return DongLaoPhoneticLexicon.isEnabled
        case .vietTiny: return VietTinyPhoneticLexicon.isEnabled
        }
    }

    func snapshot() async -> any OfflineTTSPhoneticLexicon {
        switch self {
        case .nghiTTS: return await NghiTTSPhoneticLexicon.snapshot()
        case .vieNeu: return await VieNeuPhoneticLexicon.snapshot()
        case .vtts: return await VttsPhoneticLexicon.snapshot()
        case .viPocket: return await ViPocketPhoneticLexicon.snapshot()
        case .dongLao: return await DongLaoPhoneticLexicon.snapshot()
        case .vietTiny: return await VietTinyPhoneticLexicon.snapshot()
        }
    }
}
