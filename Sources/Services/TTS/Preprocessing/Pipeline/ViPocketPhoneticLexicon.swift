import Foundation

/// Từ điển phiên âm ViPocket (`ViPocketPhoneticDictionary`) cho `OfflineTTSTextPipeline` — tra **mọi**
/// token từ trên chữ gốc (profile `.allWords`), khoá giữ dấu như vtts. Cách đọc là chữ thường, được
/// phonemizer ViPocket ở tầng engine đọc tiếp cùng lượt.
struct ViPocketPhoneticLexicon: OfflineTTSPhoneticLexicon {
    /// Công tắc "Áp dụng từ điển phiên âm ViPocket" (`vipocketDictionaryEnabled`, thiếu = bật).
    static var isEnabled: Bool {
        ViPocketPhoneticDictionary.isEnabled
    }

    static func snapshot() async -> ViPocketPhoneticLexicon {
        ViPocketPhoneticLexicon(entries: await ViPocketPhoneticDictionary.shared.all())
    }

    let entries: [String: String]

    func reading(of word: String) -> String? {
        entries[ViPocketPhoneticDictionary.normalizedKey(word)]
    }
}
