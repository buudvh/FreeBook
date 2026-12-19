import Foundation

/// Từ điển phiên âm DongLao (`DongLaoPhoneticDictionary`) cho `OfflineTTSTextPipeline` — tra **mọi**
/// token từ trên chữ gốc (profile `.allWords`), khoá giữ dấu như vtts / ViPocket. Cách đọc là chữ
/// thường; pipeline chuẩn hoá chữ số / gạch nối / macron cho SeaG2P (`dongLaoReading`) rồi engine
/// phonemize cùng lượt. Từ điển chung "Tất cả trình đọc" vẫn áp, riêng thắng chung.
struct DongLaoPhoneticLexicon: OfflineTTSPhoneticLexicon {
    /// Công tắc "Áp dụng từ điển phiên âm DongLao" (`donglaoDictionaryEnabled`, thiếu = bật).
    static var isEnabled: Bool {
        DongLaoPhoneticDictionary.isEnabled
    }

    static func snapshot() async -> DongLaoPhoneticLexicon {
        DongLaoPhoneticLexicon(entries: await DongLaoPhoneticDictionary.shared.all())
    }

    let entries: [String: String]

    func reading(of word: String) -> String? {
        entries[DongLaoPhoneticDictionary.normalizedKey(word)]
    }
}
