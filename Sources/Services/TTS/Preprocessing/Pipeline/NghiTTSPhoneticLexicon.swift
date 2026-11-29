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
        // `updateWord` lưu khoá hạ chữ thường; bước tra từng token thì tra bằng khoá đã gấp dấu phụ ⇒ thử cả hai.
        let lowered = word.lowercased()
        return entries[lowered] ?? entries[lowered.folding(options: .diacriticInsensitive, locale: nil)]
    }
}
