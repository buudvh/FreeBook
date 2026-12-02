import Foundation

/// Từ điển phiên âm NghiTTS (`TextPreprocessor.wordMap`, `non-vietnamese-words.plist`, ~30k mục) cho bước tra trên chữ gốc
/// của `OfflineTTSTextPipeline` — chỉ từ có nối (profile `.joinedWords`); từ thường do bước mã hoá Piper tự tra.
struct NghiTTSPhoneticLexicon: OfflineTTSPhoneticLexicon {
    /// Công tắc "Áp dụng từ điển" của Cấu hình NghiTTS (`preprocessorDictionaryReplacementEnabled`, thiếu = bật).
    static var isEnabled: Bool {
        let defaults = UserDefaults.standard
        let key = PreprocessorSettingKey.dictionaryReplacementEnabled
        return defaults.object(forKey: key) == nil ? true : defaults.bool(forKey: key)
    }

    static func snapshot() async -> NghiTTSPhoneticLexicon {
        NghiTTSPhoneticLexicon(entries: await TextPreprocessor.shared.getWordMap())
    }

    let entries: [String: String]

    func reading(of word: String) -> String? {
        // Lưu và tra cùng khoá giữ dấu (`PhoneticDictionaryKey`, 1.3.1211 — trước thử cả khoá hạ chữ thường lẫn khoá gấp dấu).
        entries[PhoneticDictionaryKey.normalized(word)]
    }
}
