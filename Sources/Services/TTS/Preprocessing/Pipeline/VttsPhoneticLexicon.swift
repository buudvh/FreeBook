import Foundation

/// Từ điển phiên âm vtts (`VttsPhoneticDictionary`, 1.3.1041) cho `OfflineTTSTextPipeline` — tra **mọi** token từ trên chữ
/// gốc (profile `.allWords`). Khoá giữ dấu: vtts tra cả chữ Việt, gấp dấu thì mục "ban" thay luôn "bàn".
struct VttsPhoneticLexicon: OfflineTTSPhoneticLexicon {
    /// Công tắc "Áp dụng từ điển phiên âm vtts" (`vttsDictionaryEnabled`, thiếu = bật).
    static var isEnabled: Bool {
        VttsPhoneticDictionary.isEnabled
    }

    static func snapshot() async -> VttsPhoneticLexicon {
        VttsPhoneticLexicon(entries: await VttsPhoneticDictionary.shared.all())
    }

    let entries: [String: String]

    func reading(of word: String) -> String? {
        entries[VttsPhoneticDictionary.normalizedKey(word)]
    }
}
