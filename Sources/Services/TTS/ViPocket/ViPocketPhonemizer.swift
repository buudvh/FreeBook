import Foundation

/// Chữ đã qua `OfflineTTSTextPipeline` ⇒ các chunk token đưa vào model ViPocket.
///
/// Port vòng lặp chính + chunking + encode của `phonemizeChunks` (`frontend.ts` v1.0.1):
/// trần kép **240 phoneme / 240 ký tự** mỗi chunk, tràn thì lùi tới ranh giới câu gần nhất rồi
/// ranh giới `,;:`, gặp dấu kết câu mà chunk đã ≥120 ký tự thì cắt ngay, mỗi chunk ép kết thúc
/// bằng dấu câu. Encode theo **unicode scalar** (vocab có dấu tổ hợp U+0303; đếm theo `Character`
/// sẽ lệch) với `add_blank`: `[0, bos, 0, p1, 0, …, pk, 0, eos, 0]`.
///
/// Lệch có chủ đích so với bản TS: không trần 10.000 ký tự / ném lỗi (đoạn dài chunk tiếp, không
/// chết giữa chương); phoneme ngoài vocab bỏ + đếm thay vì ném lỗi; token đơn quá dài bị cắt.
struct ViPocketPhonemizer {
    struct Chunk {
        let text: String
        let phonemes: String
        let tokens: [Int64]
    }

    struct Output {
        let chunks: [Chunk]
        /// Số token bị đánh vần / bỏ qua / ký hiệu bị bỏ / phoneme lạ bị bỏ — cho log, không nuốt im lặng.
        let spelledOOV: Int
        let skippedTokens: Int
        let ignoredSymbols: Int
        let droppedPhonemes: Int
    }

    static let maxChunkPhonemes = 240
    static let maxChunkChars = 240
    private static let allowedPunct: Set<String> = [
        ".", ",", "!", "?", ";", ":", "—", "…", "\"", "(", ")", "“", "”"
    ]

    /// Vocab `vipocket-v1` 84 token (`vocab.json` của kho model): pad 0, bos 1, eos 2, space 3.
    static let tokenToID: [UnicodeScalar: Int64] = {
        let ordered = " ,.!?;:—…()\"“”→↘↗↓ʔˈˌːʲʰ\u{0303}abcdefhijklmnoprstuvwxyzæçðŋɐɑɔəɚɛɜɡɣɪʝɬɲɹɾʂʃʈʊʌʒʤʧθᵻɯɤʋ"
        var table: [UnicodeScalar: Int64] = [:]
        for (offset, scalar) in ordered.unicodeScalars.enumerated() {
            table[scalar] = Int64(offset + 3)
        }
        return table
    }()

    let dictionary: SeaG2P

    func phonemize(_ prepared: OfflineTTSTextPipeline.Prepared) -> Output {
        let tokens = Self.tokenize(prepared.text)
        let hints = tokens.map { ViPocketFrontend.classifyTokenLang($0, dictionary: dictionary) }

        var chunks: [Chunk] = []
        var words: [String] = []
        var phones: [String] = []
        var spelledOOV = 0
        var skippedTokens = 0
        var ignoredSymbols = 0
        var droppedPhonemes = 0

        func flush(count: Int? = nil) {
            let take = count ?? words.count
            var phonemeText = Self.joinPhones(Array(phones.prefix(take)))
            let text = Self.joinPhones(Array(words.prefix(take)))
            words = Array(words.dropFirst(take))
            phones = Array(phones.dropFirst(take))
            guard !phonemeText.isEmpty else { return }
            phonemeText = Self.ensureTerminalPunct(phonemeText)
            let encoded = Self.encode(phonemeText)
            droppedPhonemes += encoded.dropped
            chunks.append(Chunk(text: text, phonemes: phonemeText, tokens: encoded.tokens))
        }

        func splitIndex() -> Int {
            for boundary in [[".", "!", "?", "…"], [",", ";", ":"]] {
                var index = words.count - 1
                while index > 0 {
                    if boundary.contains(words[index - 1]) { return index }
                    index -= 1
                }
            }
            return words.count
        }

        for (index, token) in tokens.enumerated() {
            let lower = token.lowercased()
            var phoneText: String
            if let first = token.unicodeScalars.first, CharacterSet.letters.contains(first) {
                let override = ViPocketFrontend.pronunciations[lower]
                let explicitSpelled = ViPocketFrontend.isExplicitSpelledAcronym(token)
                let isSpelled = override == nil
                    && (explicitSpelled || ViPocketFrontend.isAllCapsAcronym(token))
                if let override {
                    phoneText = ViPocketFrontend.adaptPhonemes(
                        raw: override, sourceWord: token, isEnglish: true
                    )
                } else if isSpelled {
                    // Token toàn hoa là từ tiếng Anh thật (HELLO) thì đọc như từ, không đánh vần.
                    if !explicitSpelled,
                       let found = dictionary.lookupViPocket(word: token, preferEnglish: true),
                       found.isEnglish, !found.isCommon {
                        phoneText = ViPocketFrontend.adaptPhonemes(
                            raw: found.raw, sourceWord: token, isEnglish: true
                        )
                    } else {
                        phoneText = ViPocketFrontend.spellLetters(token) ?? ""
                    }
                } else {
                    let preferEnglish = hints[index] == .ambiguous
                        && ViPocketFrontend.shouldPreferEnglish(
                            tokens: tokens, hints: hints, index: index
                        )
                    if preferEnglish, lower == "a" {
                        // Mạo từ "a" không nhấn /ɐ/, không phải /ˈeɪ/ của chữ cái A.
                        phoneText = "ɐ"
                    } else if let found = dictionary.lookupViPocket(
                        word: token, preferEnglish: preferEnglish
                    ) {
                        phoneText = ViPocketFrontend.adaptPhonemes(
                            raw: found.raw, sourceWord: token, isEnglish: found.isEnglish
                        )
                    } else if let compound = ViPocketFrontend.compoundReading(
                        token, dictionary: dictionary
                    ) {
                        phoneText = compound
                    } else {
                        spelledOOV += 1
                        phoneText = ViPocketFrontend.spellLetters(token) ?? ""
                        if phoneText.isEmpty {
                            skippedTokens += 1
                            continue
                        }
                    }
                }
            } else if Self.allowedPunct.contains(token) {
                phoneText = token
            } else {
                ignoredSymbols += 1
                continue
            }

            // Token đơn dài hơn trần chunk: cắt phoneme thay vì ném lỗi như bản TS.
            if phoneText.unicodeScalars.count > Self.maxChunkPhonemes {
                phoneText = String(
                    String.UnicodeScalarView(phoneText.unicodeScalars.prefix(Self.maxChunkPhonemes))
                )
            }

            while !words.isEmpty,
                  Self.joinedScalarCount(phones + [phoneText]) > Self.maxChunkPhonemes
                    || (words + [token]).joined(separator: " ").count > Self.maxChunkChars {
                flush(count: splitIndex())
            }
            words.append(token)
            phones.append(phoneText)

            if ViPocketFrontend.isSentenceBreak(token),
               words.joined(separator: " ").count >= 120 {
                flush()
            }
        }
        flush()

        if chunks.isEmpty {
            chunks.append(Chunk(text: ".", phonemes: ".", tokens: Self.encode(".").tokens))
        }
        return Output(
            chunks: chunks,
            spelledOOV: spelledOOV,
            skippedTokens: skippedTokens,
            ignoredSymbols: ignoredSymbols,
            droppedPhonemes: droppedPhonemes
        )
    }

    // MARK: - Tokenize / ghép / encode

    /// Từ = chữ + dấu tổ hợp, cho phép `'` / `’` / `-` nội bộ ("fine-tuning", "don't" là một token);
    /// còn lại mỗi ký tự không khoảng trắng là một token dấu câu. Khuôn regex của bản TS.
    static func tokenize(_ text: String) -> [String] {
        let pattern = "[\\p{L}\\p{M}]+(?:['’-][\\p{L}\\p{M}]+)*|[^\\s\\p{L}\\p{M}]"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let nsText = text as NSString
        return regex.matches(
            in: text, range: NSRange(location: 0, length: nsText.length)
        ).map { nsText.substring(with: $0.range) }
    }

    private static func joinedScalarCount(_ items: [String]) -> Int {
        items.reduce(0) { $0 + $1.unicodeScalars.count }
            + max(0, items.count - 1)
    }

    /// Nối bằng khoảng trắng rồi dính dấu câu vào từ trước (khuôn bản TS).
    private static func joinPhones(_ items: [String]) -> String {
        var result = items.joined(separator: " ")
        for punct in [".", ",", "!", "?", ";", ":", "…"] {
            result = result.replacingOccurrences(of: " " + punct, with: punct)
        }
        return result.trimmingCharacters(in: .whitespaces)
    }

    private static func ensureTerminalPunct(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        var core = text
        while let last = core.last, "\"”)".contains(last) { core.removeLast() }
        if let last = core.last, ".!?…".contains(last) { return text }
        if let last = core.last, ",;:".contains(last) {
            var trimmed = text
            while let tail = trimmed.last, ",;:".contains(tail) { trimmed.removeLast() }
            return trimmed + "."
        }
        return text + "."
    }

    /// Phoneme ⇒ token `add_blank`. Phoneme lạ bỏ + đếm (không ném lỗi giữa chương).
    static func encode(_ phonemes: String) -> (tokens: [Int64], dropped: Int) {
        var ids: [Int64] = [1]
        var dropped = 0
        for scalar in phonemes.unicodeScalars {
            if let id = tokenToID[scalar] {
                ids.append(id)
            } else {
                dropped += 1
            }
        }
        ids.append(2)
        var tokens: [Int64] = []
        tokens.reserveCapacity(ids.count * 2 + 1)
        for id in ids {
            tokens.append(0)
            tokens.append(id)
        }
        tokens.append(0)
        return (tokens, dropped)
    }
}
