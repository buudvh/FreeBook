import Foundation

/// Frontend G2P của ViPocket — port Swift của frontend Rust `vipocket-frontend-v2.1.3`
/// (crate `vipocket-phonemizer` v0.4.0, `phonemizer.rs`), bản đi kèm model v2. Phần tách từ ghép
/// tiếng Anh nằm ở `ViPocketEnglishCompound`, âm tiết Việt / OOV non-ASCII ở
/// `ViPocketVietnameseSyllable`, vòng lặp chunk + encode ở `ViPocketPhonemizer`.
///
/// Phần **không** port: bộ đọc `sea_g2p.bin` (dùng `SeaG2P` sẵn có + `SeaG2P+ViPocket`),
/// `normalize.rs` (`OfflineTTSTextPipeline` đã đọc số / ngày / tiền / đơn vị theo tiếng Việt —
/// profile `.viPocket` giữ số đọc tiếng Việt, không đọc số tiếng Anh như mục normalize v2.1)
/// và trần 10.000 ký tự / ném lỗi phoneme lạ (bỏ + đếm ở bước encode, khuôn `VieNeuConfig.encode`).
enum ViPocketFrontend {
    // MARK: - Bảng cứng (nguyên văn phonemizer.rs v2.1.3)

    /// [trọng âm phụ, trọng âm chính] khi đánh vần chữ cái — chữ cuối nhận trọng âm chính.
    static let letters: [Character: (String, String)] = [
        "a": ("ˌeɪ", "ˈeɪ"), "b": ("bˌiː", "bˈiː"), "c": ("sˌiː", "sˈiː"),
        "d": ("dˌiː", "dˈiː"), "e": ("ˌiː", "ˈiː"), "f": ("ˌɛf", "ˈɛf"),
        "g": ("ʤˌiː", "ʤˈiː"), "h": ("ˌeɪʧ", "ˈeɪʧ"), "i": ("ˌaɪ", "ˈaɪ"),
        "j": ("ʤˌeɪ", "ʤˈeɪ"), "k": ("kˌeɪ", "kˈeɪ"), "l": ("ˌɛl", "ˈɛl"),
        "m": ("ˌɛm", "ˈɛm"), "n": ("ˌɛn", "ˈɛn"), "o": ("ˌoʊ", "ˈoʊ"),
        "p": ("pˌiː", "pˈiː"), "q": ("kjˌuː", "kjˈuː"), "r": ("ˌɑːɹ", "ˈɑːɹ"),
        "s": ("ˌɛs", "ˈɛs"), "t": ("tˌiː", "tˈiː"), "u": ("jˌuː", "jˈuː"),
        "v": ("vˌiː", "vˈiː"), "w": ("dˌʌbəljuː", "dˈʌbəljuː"), "x": ("ˌɛks", "ˈɛks"),
        "y": ("wˌaɪ", "wˈaɪ"), "z": ("zˌiː", "zˈiː")
    ]

    /// Cách đọc tiếng Anh / thuật ngữ cố định — luôn tiếng Anh, bỏ qua luật tiếng Việt.
    static let pronunciations: [String: String] = [
        "onnx": "<en>ˈɑːnɪks", "pytorch": "<en>pˈaɪtɔːɹʧ",
        "kubernetes": "<en>kˌuːbɚnˈɛtiːz", "langchain": "<en>lˈæŋʧeɪn",
        "langgraph": "<en>lˈæŋɡɹæf", "langfuse": "<en>lˈæŋfjuːz",
        "supabase": "<en>sˈuːpəbeɪs", "qwen": "<en>kwˈɛn",
        "ollama": "<en>oʊlˈɑːmə", "nemotron": "<en>nˈɛmətɹɑːn",
        "groq": "<en>ɡɹˈɑːk", "runpod": "<en>ɹˈʌnpɑːd",
        "chatgpt": "<en>ʧˈæt ʤˌiːpˌiːtˈiː", "dall-e": "<en>dˈɑːli",
        "ios": "<en>aɪ oʊ ˈɛs", "macos": "<en>mˈæk oʊ ˈɛs",
        "wifi": "<en>wˈaɪfaɪ", "wi-fi": "<en>wˈaɪfaɪ",
        "json": "<en>ʤˈeɪsən", "yaml": "<en>jˈæməl", "toml": "<en>tˈɑːməl",
        "oauth": "<en>oʊ ˈɔːθ", "nginx": "<en>ˈɛnʤɪn ˈɛks",
        "antigravity": "<en>ˌæntiɡɹˈævɪti", "kokoro": "<en>kˈoʊkəɹoʊ",
        "vieneu": "<en>vˌiːˈɛn jˈuː", "vipocket": "<en>vˌiːpˈɑːkɪt",
        "vocos": "<en>vˈoʊkoʊs", "matcha": "<en>mˈɑːʧə",
        "onnxruntime": "<en>ˈɑːnɪks ɹˈʌntaɪm", "xnnpack": "<en>ˌɛksˌɛnˈɛn pˈæk",
        "phonemizer": "<en>fˈoʊnəmˌaɪzɚ", "vits": "<en>vˈɪts",
        "vits2": "<en>vˈɪts tˈuː",
        "ram": "<en>ɹˈæm", "rom": "<en>ɹˈɑːm", "sim": "<en>sˈɪm",
        "tech": "<en>tˈɛk", "app": "<en>ˈæp", "ok": "<en>oʊkˈeɪ",
        "okay": "<en>oʊkˈeɪ"
    ]

    /// Từ viết tắt **luôn** đánh vần từng chữ (không thể là từ tiếng Việt).
    static let spelledAcronyms: Set<String> = [
        "cpu", "gpu", "npu", "xpu", "api", "sdk", "tts", "asr", "llm", "nlp",
        "vad", "wer", "cer", "rtf", "url", "sql", "html", "css", "http",
        "https", "aws", "gcp", "otp", "adk", "adlc", "apk", "ipa", "pcm",
        "wav", "fp", "vnd", "usd"
    ]

    /// Chỉ đánh vần khi viết HOA (dạng thường là từ tiếng Việt: "ai", "ui", "it", "us").
    static let uppercaseSpelledAcronyms: Set<String> = [
        "AI", "UI", "UX", "VC", "IDE", "ID", "INT", "G",
        "IQ", "EQ", "AQ", "QA", "HR", "PR", "CV",
        "VR", "AR", "IT", "US", "UK", "EU", "UN"
    ]

    /// Token 3 chữ hoa đọc được như từ (PIN, PRO, LED…) — ngoại lệ của luật đánh vần 3 chữ hoa.
    static let pronounceableThreeLetterCaps: Set<String> = [
        "PIN", "PRO", "MAX", "MIN", "TOP", "HOT", "NEW", "OLD", "YES", "NOT",
        "THE", "AND", "FOR", "YOU", "ALL", "ONE", "TWO", "SIX", "TEN", "NET",
        "WEB", "BOX", "MAC", "WIN", "ZIP", "LAB", "HUB", "BOT", "DEV", "OPS",
        "DOC", "LOG", "BUG", "FIX", "TAG", "KEY", "MAP", "SET", "GET", "PUT",
        "RUN", "ADD", "END", "FUN", "BIT", "GAS", "OIL", "TAX", "LED"
    ]

    /// Homograph Việt–Anh bổ sung ngoài bảng `common` của sea-g2p — chỉ dùng khi ngữ cảnh
    /// nghiêng tiếng Anh, còn lại tra từ điển như thường (đọc tiếng Việt).
    static let extraHomographs: [String: String] = [
        "run": "<en>ɹˈʌn", "ran": "<en>ɹˈæn", "hang": "<en>hˈæŋ",
        "hung": "<en>hˈʌŋ", "rang": "<en>ɹˈæŋ", "rung": "<en>ɹˈʌŋ",
        "dim": "<en>dˈɪm", "ray": "<en>ɹˈeɪ", "tin": "<en>tˈɪn",
        "nun": "<en>nˈʌn"
    ]

    /// Token có thể mở đầu cụm tiếng Anh — được phép thắng homograph dù phía trái là tiếng Việt.
    static let englishPhraseStarters: Set<String> = [
        "a", "an", "the", "in", "on", "at", "to", "for", "of", "by",
        "from", "with", "as", "is", "are", "was", "were", "be", "do",
        "get", "set", "can", "may", "will"
    ]

    static func isExplicitSpelledAcronym(_ token: String) -> Bool {
        spelledAcronyms.contains(token.lowercased())
            || uppercaseSpelledAcronyms.contains(token)
    }

    /// Token toàn chữ hoa ASCII 2–5 chữ — coi là từ viết tắt trừ khi là từ tiếng Anh thật.
    static func isAllCapsAcronym(_ token: String) -> Bool {
        (2...5).contains(token.count)
            && token.unicodeScalars.allSatisfy { (65...90).contains($0.value) }
    }

    /// Acronym số nhiều `^[A-Z]{2,5}s$` (APIs, PDFs, OSs) — đánh vần stem + hậu tố số nhiều.
    static func isPluralAcronym(_ token: String) -> Bool {
        guard (3...6).contains(token.count), token.hasSuffix("s") else { return false }
        return token.dropLast().unicodeScalars.allSatisfy { (65...90).contains($0.value) }
    }

    static func isASCIIUppercase(_ token: String, count: Int) -> Bool {
        token.count == count
            && token.unicodeScalars.allSatisfy { (65...90).contains($0.value) }
    }

    static func hasNonASCII(_ token: String) -> Bool {
        token.unicodeScalars.contains { $0.value >= 128 }
    }

    // MARK: - Đánh vần / adapt

    static func spellLetters(_ word: String) -> String? {
        let chars = Array(word.lowercased())
        var parts: [String] = []
        for (index, char) in chars.enumerated() {
            guard let pair = letters[char] else { return nil }
            parts.append(index == chars.count - 1 ? pair.1 : pair.0)
        }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    /// Cách đọc từ điển dính không khoảng trắng (CEO → `sˌiːˌiːˈoʊ`) thực chất là đánh vần:
    /// bỏ khoảng trắng + trọng âm mà bằng dạng đánh vần thì dùng dạng đánh vần có khoảng trắng.
    static func isConcatenatedSpelling(adapted: String, spelled: String) -> Bool {
        guard !spelled.isEmpty else { return false }
        let strip = { (text: String) in text.filter { !" ˈˌ".contains($0) } }
        return strip(adapted) == strip(spelled)
    }

    /// Hậu tố số nhiều tiếng Anh sau chữ cuối của stem: /s/ sau F, /ɪz/ sau S/X/H, còn lại /z/.
    static func pluralAcronymSuffix(last: Character) -> String {
        switch String(last).uppercased() {
        case "F": return "s"
        case "S", "X", "H": return "ɪz"
        default: return "z"
        }
    }

    /// IPA thô của sea-g2p ⇒ alphabet vocab ViPocket. Mọi ngôn ngữ: `r→ɹ`, `ç→k`, `ɬ→l`,
    /// bỏ `ʲ` và dấu ngã tổ hợp U+0303. Tiếng Việt thêm: thanh digit/`ɜ` thành mũi tên,
    /// trọng âm phụ `ˌ` nâng thành chính `ˈ`, sửa phụ âm đầu theo chính tả
    /// (`th→θ`, `tr→ʈʂ`, `gi→ʝ`, `s→ʂ`). Tiếng Anh giữ nguyên trọng âm phụ.
    static func adaptPhonemes(raw: String, sourceWord: String, isEnglish: Bool) -> String {
        var phones = raw
            .replacingOccurrences(of: "<en>", with: "")
            .replacingOccurrences(of: "</en>", with: "")
            .replacingOccurrences(of: "tʃ", with: "ʧ")
            .replacingOccurrences(of: "dʒ", with: "ʤ")
            .replacingOccurrences(of: "t\u{032A}", with: "t")
            .replacingOccurrences(of: "ɗ", with: "d")
            .replacingOccurrences(of: "ʐ", with: "ʒ")
            .replacingOccurrences(of: "e-", with: "æ")
            .replacingOccurrences(of: "\u{032A}", with: "")
            .replacingOccurrences(of: "\u{0329}", with: "")
            .replacingOccurrences(of: "r", with: "ɹ")
            .replacingOccurrences(of: "ç", with: "k")
            .replacingOccurrences(of: "ɬ", with: "l")
            .replacingOccurrences(of: "\u{02B2}", with: "")
            .replacingOccurrences(of: "\u{0303}", with: "")

        guard !isEnglish else { return phones }
        let tones: [Character: String] = [
            "1": "→", "7": "→", "2": "↘", "3": "↗", "ɜ": "↗",
            "4": "↓", "5": "ʔ↗", "6": "ʔ↓", "ˌ": "ˈ"
        ]
        phones = phones.reduce(into: "") { result, char in
            result += tones[char] ?? String(char)
        }
        let lower = sourceWord.lowercased()
        if lower.hasPrefix("th") {
            phones = replaceFirst("t", with: "θ", in: phones)
        } else if lower.hasPrefix("tr") {
            phones = replaceFirst("ʧ", with: "ʈʂ", in: phones)
        } else if lower.hasPrefix("gi") {
            phones = replaceFirst("z", with: "ʝ", in: phones)
        } else if lower.hasPrefix("s"),
                  let second = lower.dropFirst().first,
                  !"chklmnptw".contains(second) {
            phones = replaceFirst("s", with: "ʂ", in: phones)
        } else if lower == "s" {
            phones = replaceFirst("s", with: "ʂ", in: phones)
        }
        return phones
    }

    private static func replaceFirst(_ target: String, with replacement: String, in text: String) -> String {
        guard let range = text.range(of: target) else { return text }
        return text.replacingCharacters(in: range, with: replacement)
    }

    // MARK: - Phân loại ngôn ngữ / homograph

    enum LangHint {
        case english, vietnamese, ambiguous, punct
    }

    static func classifyTokenLang(_ token: String, dictionary: SeaG2P) -> LangHint {
        guard let first = token.unicodeScalars.first,
              CharacterSet.letters.contains(first) else { return .punct }
        let lower = token.lowercased()
        if pronunciations[lower] != nil { return .english }
        if hasNonASCII(token) { return .vietnamese }
        if isExplicitSpelledAcronym(token) || isAllCapsAcronym(token)
            || isPluralAcronym(token) { return .english }
        if lower.contains(where: { "fjwz".contains($0) }) { return .english }
        if extraHomographs[lower] != nil
            || dictionary.isTrueLevelHomographViPocket(word: token) { return .ambiguous }
        if let found = dictionary.lookupViPocket(word: token) {
            return found.isEnglish ? .english : .vietnamese
        }
        return .english
    }

    /// Homograph: xét ±2 từ kề trong cùng câu (không vượt `. ! ? ; …`). Hai từ Anh liên tiếp
    /// một phía không thắng nếu từ kề phía kia là tiếng Việt, trừ token mở đầu được cụm Anh
    /// (`englishPhraseStarters` hoặc 1 chữ hoa) ở phía phải.
    static func shouldPreferEnglish(
        tokens: [String],
        hints: [LangHint],
        index: Int
    ) -> Bool {
        if isAllCapsAcronym(tokens[index]) { return true }
        let lower = tokens[index].lowercased()
        var enCount = 0
        var viCount = 0
        var left1En = false
        var left2En = false
        var left1Vi = false
        var right1En = false
        var right2En = false
        var right1Vi = false

        var seen = 0
        var j = index - 1
        while j >= 0, seen < 2 {
            if hints[j] == .punct {
                if isSentenceBreak(tokens[j]) { break }
            } else {
                seen += 1
                if hints[j] == .english {
                    enCount += 1
                    if seen == 1 { left1En = true } else { left2En = true }
                } else if hints[j] == .vietnamese {
                    viCount += 1
                    if seen == 1 { left1Vi = true }
                }
            }
            j -= 1
        }
        seen = 0
        j = index + 1
        while j < tokens.count, seen < 2 {
            if hints[j] == .punct {
                if isSentenceBreak(tokens[j]) { break }
            } else {
                seen += 1
                if hints[j] == .english {
                    enCount += 1
                    if seen == 1 { right1En = true } else { right2En = true }
                } else if hints[j] == .vietnamese {
                    viCount += 1
                    if seen == 1 { right1Vi = true }
                }
            }
            j += 1
        }

        let canStartRightEnPhrase = englishPhraseStarters.contains(lower)
            || (tokens[index].count == 1 && isASCIIUppercase(tokens[index], count: 1))
        if left1En, right1En { return true }
        if left1En, left2En, !right1Vi { return true }
        if right1En, right2En, (!left1Vi || canStartRightEnPhrase) { return true }
        if left1Vi, !canStartRightEnPhrase, viCount >= 1, enCount <= 2 { return false }
        if enCount > viCount { return true }
        return enCount >= 1 && viCount == 0
    }

    /// Chốt homograph lặp tới điểm cố định: token mơ hồ đã chốt tiếng Anh thành gợi ý tiếng Anh
    /// cho token mơ hồ kề bên (lan truyền dọc cụm Anh).
    static func resolveHomographPreferences(
        tokens: [String],
        hints: [LangHint]
    ) -> [Bool] {
        var effectiveHints = hints
        var preferEnglish = Array(repeating: false, count: tokens.count)
        var changed = true
        while changed {
            changed = false
            for index in tokens.indices where effectiveHints[index] == .ambiguous {
                if shouldPreferEnglish(tokens: tokens, hints: effectiveHints, index: index) {
                    preferEnglish[index] = true
                    effectiveHints[index] = .english
                    changed = true
                }
            }
        }
        return preferEnglish
    }

    static func isSentenceBreak(_ token: String) -> Bool {
        [".", "!", "?", ";", "…"].contains(token)
    }

    /// Tiêu đề ALL-CAPS: ≥2 token nhiều chữ và không token nào có chữ thường — tắt luật đánh
    /// vần 2–3 chữ / all-caps (đọc như từ), acronym explicit vẫn đánh vần.
    static func isAllCapsHeading(tokens: [String]) -> Bool {
        var alphaMultiCount = 0
        var anyLowercase = false
        for token in tokens where token.count >= 2 && token.contains(where: { $0.isLetter }) {
            alphaMultiCount += 1
            if token.contains(where: { $0.isLowercase }) { anyLowercase = true }
        }
        return alphaMultiCount >= 2 && !anyLowercase
    }
}
