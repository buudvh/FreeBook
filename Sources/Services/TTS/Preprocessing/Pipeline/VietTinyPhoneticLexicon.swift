import Foundation

/// Từ điển phiên âm VietTiny (`VietTinyPhoneticDictionary`) cho `OfflineTTSTextPipeline` — tra **mọi**
/// token từ trên chữ gốc (profile `.allWords`), khoá giữ dấu như vtts. Cách đọc là chữ thường, được
/// G2P VietTiny ở tầng engine tự phiên âm tiếp cùng lượt.
struct VietTinyPhoneticLexicon: OfflineTTSPhoneticLexicon {
    /// Công tắc "Áp dụng từ điển phiên âm VietTiny" (`viettinyDictionaryEnabled`, thiếu = bật).
    static var isEnabled: Bool {
        VietTinyPhoneticDictionary.isEnabled
    }

    static func snapshot() async -> VietTinyPhoneticLexicon {
        VietTinyPhoneticLexicon(entries: await VietTinyPhoneticDictionary.shared.all())
    }

    let entries: [String: String]

    func reading(of word: String) -> String? {
        entries[VietTinyPhoneticDictionary.normalizedKey(word)]
    }
}
