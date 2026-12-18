import Foundation

/// Frontend G2P của ViPocket — port Swift của `frontend.ts` bản `vipocket-frontend-v1.0.1` (Apache-2.0),
/// bản đi kèm model đã train và `run.py` hiện tại. Bản Rust v2.1 mới hơn (số tiếng Anh, homograph bổ
/// sung) chưa port: đổi frontend là đổi phân phối phoneme so với lúc train, cần nghe thử riêng.
///
/// Phần **không** port: bộ đọc `sea_g2p.bin` (dùng `SeaG2P` sẵn có + `SeaG2P+ViPocket`) và
/// `normalize_text.ts` (`OfflineTTSTextPipeline` đã đọc số / ngày / tiền / đơn vị giàu hơn; phần bù
/// còn thiếu nằm ở bước mã hoá `ViPocketTextEncoding`).
///
/// Khác bản TS một điểm có chủ đích: phoneme ngoài vocab bị **bỏ + đếm** ở bước encode thay vì ném
/// lỗi giữa chương sách (khuôn `VieNeuConfig.encode`).
enum ViPocketFrontend {
    // MARK: - Bảng cứng (nguyên văn frontend.ts)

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

    /// Chỉ đánh vần khi viết HOA (dạng thường là từ tiếng Việt: "ai", "ui").
    static let uppercaseSpelledAcronyms: Set<String> = [
        "AI", "UI", "UX", "VC", "IDE", "ID", "INT", "G"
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

    /// IPA thô của sea-g2p ⇒ alphabet vocab ViPocket. Tiếng Việt: thanh digit/`ɜ` thành mũi tên,
    /// sửa phụ âm đầu theo chính tả (`th→θ`, `tr→ʈʂ`, `gi→ʝ`, `s→ʂ`). Tiếng Anh giữ nguyên thanh.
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

        guard !isEnglish else { return phones }
        let tones: [Character: String] = [
            "1": "→", "7": "→", "2": "↘", "3": "↗", "ɜ": "↗",
            "4": "↓", "5": "ʔ↗", "6": "ʔ↓"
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
        if isExplicitSpelledAcronym(token) || isAllCapsAcronym(token) { return .english }
        if lower.contains(where: { "fjwz".contains($0) }) { return .english }
        if dictionary.isTrueLevelHomographViPocket(word: token) { return .ambiguous }
        if let found = dictionary.lookupViPocket(word: token) {
            return found.isEnglish ? .english : .vietnamese
        }
        return .english
    }

    /// Homograph: đếm gợi ý tiếng Anh / Việt của ±2 từ kề trong cùng câu (không vượt `. ! ? ; …`).
    static func shouldPreferEnglish(
        tokens: [String],
        hints: [LangHint],
        index: Int
    ) -> Bool {
        if isAllCapsAcronym(tokens[index]) { return true }
        var enCount = 0
        var viCount = 0
        var leftEn = [false, false]
        var rightEn = [false, false]

        var seen = 0
        var j = index - 1
        while j >= 0, seen < 2 {
            if hints[j] == .punct {
                if isSentenceBreak(tokens[j]) { break }
            } else {
                seen += 1
                if hints[j] == .english {
                    enCount += 1
                    leftEn[seen - 1] = true
                } else if hints[j] == .vietnamese {
                    viCount += 1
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
                    rightEn[seen - 1] = true
                } else if hints[j] == .vietnamese {
                    viCount += 1
                }
            }
            j += 1
        }

        if leftEn[0], rightEn[0] { return true }
        if (leftEn[0] && leftEn[1]) || (rightEn[0] && rightEn[1]) { return true }
        if enCount > viCount { return true }
        if enCount >= 1, viCount == 0 { return true }
        return false
    }

    static func isSentenceBreak(_ token: String) -> Bool {
        [".", "!", "?", ";", "…"].contains(token)
    }

    // MARK: - Tách từ ghép tiếng Anh ngoài từ điển

    /// Từ ghép lạ (DeepSeek, fine-tuning, openrouter): tách gạch nối → camelCase → quy hoạch động
    /// tách từ dính 6–28 chữ thành ≥2 từ con tiếng Anh có trong từ điển.
    static func compoundReading(_ word: String, dictionary: SeaG2P) -> String? {
        if word.contains("-") {
            let parts = word.split(separator: "-").map(String.init)
            if parts.count > 1 {
                let readings = parts.map { resolveAtom($0, dictionary: dictionary) ?? resolveCamel($0, dictionary: dictionary) }
                if readings.allSatisfy({ $0 != nil }) {
                    return readings.compactMap { $0 }.joined(separator: " ")
                }
            }
        }
        return resolveCamel(word, dictionary: dictionary)
            ?? splitJoined(word, dictionary: dictionary)
    }

    private static func lookupEnglish(_ part: String, dictionary: SeaG2P) -> String? {
        if let override = pronunciations[part.lowercased()] {
            return adaptPhonemes(raw: override, sourceWord: part, isEnglish: true)
        }
        guard let found = dictionary.lookupViPocket(word: part, preferEnglish: true),
              found.isEnglish else { return nil }
        return adaptPhonemes(raw: found.raw, sourceWord: part, isEnglish: true)
    }

    private static func resolveAtom(_ part: String, dictionary: SeaG2P) -> String? {
        if let override = pronunciations[part.lowercased()] {
            return adaptPhonemes(raw: override, sourceWord: part, isEnglish: true)
        }
        if isExplicitSpelledAcronym(part) || isAllCapsAcronym(part) {
            return spellLetters(part)
        }
        return lookupEnglish(part, dictionary: dictionary)
            ?? splitJoined(part, dictionary: dictionary)
    }

    private static func resolveCamel(_ part: String, dictionary: SeaG2P) -> String? {
        let chars = Array(part)
        guard chars.count > 1 else { return nil }
        var parts: [String] = []
        var start = 0
        for index in 1..<chars.count {
            let previous = chars[index - 1]
            let current = chars[index]
            let nextIsLower = index + 1 < chars.count && chars[index + 1].isLowercase
            let boundary = (previous.isLowercase && current.isUppercase)
                || (previous.isUppercase && current.isUppercase && nextIsLower)
            if boundary {
                parts.append(String(chars[start..<index]))
                start = index
            }
        }
        parts.append(String(chars[start...]))
        guard parts.count > 1 else { return nil }
        let readings = parts.map { resolveAtom($0, dictionary: dictionary) }
        guard readings.allSatisfy({ $0 != nil }) else { return nil }
        return readings.compactMap { $0 }.joined(separator: " ")
    }

    private static func splitJoined(_ part: String, dictionary: SeaG2P) -> String? {
        let text = part.lowercased()
        guard (6...28).contains(text.count),
              text.unicodeScalars.allSatisfy({ (97...122).contains($0.value) }) else { return nil }
        let chars = Array(text)
        var best: [[String]?] = Array(repeating: nil, count: chars.count + 1)
        best[0] = []
        for end in 3...chars.count {
            for start in 0...(end - 3) {
                guard let before = best[start] else { continue }
                if let current = best[end], current.count <= before.count + 1 { continue }
                let piece = String(chars[start..<end])
                if let reading = lookupEnglish(piece, dictionary: dictionary) {
                    best[end] = before + [reading]
                }
            }
        }
        guard let found = best[chars.count], found.count > 1 else { return nil }
        return found.joined(separator: " ")
    }
}
