import Foundation

/// Tra cứu `sea_g2p.bin` theo đúng ngữ nghĩa frontend ViPocket (`vipocket-frontend-v1.0.1`,
/// `SeaDictionary.lookup` / `isTrueLevelHomograph`) — **khác** đường VieNeu hiện hữu:
///
/// - Bảng `common` (231 homograph Việt–Anh) tra **trước** bảng `merged`, trả kèm cờ tiếng Anh để
///   bước adapt không áp luật thanh điệu / phụ âm đầu tiếng Việt lên cách đọc tiếng Anh.
/// - Homograph mà bản Việt có thanh phi-ngang (digit 2–6 / `ɜ`) còn chữ nhập thuần ASCII
///   ("it" → "ít", "chip" → "chíp") thì ép đọc tiếng Anh: trong văn bản Việt có dấu, chữ không dấu
///   đó là tiếng Anh, không phải chữ Việt thiếu dấu.
/// - Không đụng logic VieNeu (`phonemize`, `propagateLanguage` giữ nguyên).
///
/// `SeaG2P` không an toàn đa luồng (cache `var` trần) ⇒ engine ViPocket giữ một instance riêng và
/// chỉ gọi trong lượt tổng hợp đã qua `PiperSynthesisCoordinator` (mỗi lúc một lượt).
extension SeaG2P {
    struct ViPocketLookup {
        /// IPA thô nguyên văn từ `sea_g2p.bin` (còn `<en>`, thanh là digit/`ɜ`).
        let raw: String
        let isEnglish: Bool
        /// `true` khi lấy từ bảng homograph và không bị ép tiếng Anh vì thanh phi-ngang.
        let isCommon: Bool
    }

    /// Thanh phi-ngang trong IPA thô tiếng Việt của sea-g2p.
    private static let nonLevelTone = CharacterSet(charactersIn: "23456\u{025C}")

    func lookupViPocket(word: String, preferEnglish: Bool = false) -> ViPocketLookup? {
        let key = word.lowercased().precomposedStringWithCanonicalMapping
        if let (vi, en) = cachedLookupCommon(word: key) {
            let forceEnglish = Self.isASCII(key)
                && vi.unicodeScalars.contains { Self.nonLevelTone.contains($0) }
            let useEnglish = preferEnglish || forceEnglish
            let raw = useEnglish ? en : vi
            return ViPocketLookup(
                raw: raw,
                isEnglish: useEnglish || raw.hasPrefix("<en>"),
                isCommon: !forceEnglish
            )
        }
        guard let raw = cachedLookupMerged(word: key) else { return nil }
        return ViPocketLookup(raw: raw, isEnglish: raw.hasPrefix("<en>"), isCommon: false)
    }

    /// Homograph ngang thật: có trong bảng `common` và không rơi vào luật ép tiếng Anh ở trên.
    /// Frontend dùng để đánh dấu token mơ hồ rồi quyết theo ngữ cảnh ±2 từ.
    func isTrueLevelHomographViPocket(word: String) -> Bool {
        let key = word.lowercased().precomposedStringWithCanonicalMapping
        guard let (vi, _) = cachedLookupCommon(word: key) else { return false }
        if Self.isASCII(key), vi.unicodeScalars.contains(where: { Self.nonLevelTone.contains($0) }) {
            return false
        }
        return true
    }

    private static func isASCII(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy { $0.value < 128 }
    }
}
