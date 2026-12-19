import Foundation

/// Từ điển phiên âm VieNeu (`VieNeuJapaneseDictionary`) cho `OfflineTTSTextPipeline`: bước tra từ nối trên chữ gốc và bước
/// mã hoá của VieNeu (`VieNeuJapanesePreprocessor.encode` nhận `entries`) dùng **cùng** một bản chụp.
struct VieNeuPhoneticLexicon: OfflineTTSPhoneticLexicon {
    /// Công tắc "Áp dụng từ điển phiên âm VieNeu" (`vieneuDictionaryEnabled`, thiếu = **bật**
    /// từ 1.3.1386 — anh Bửu: mặc định mọi trình offline bật từ điển phiên âm; đã tắt thủ
    /// công thì khoá có `false` nên vẫn tôn trọng).
    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: VieNeuJapanesePreprocessor.dictionaryEnabledKey) as? Bool ?? true
    }

    static func snapshot() async -> VieNeuPhoneticLexicon {
        VieNeuPhoneticLexicon(entries: await VieNeuJapaneseDictionary.shared.all())
    }

    let entries: [String: String]

    func reading(of word: String) -> String? {
        entries[VieNeuJapaneseDictionary.normalizedKey(word)]
    }
}
