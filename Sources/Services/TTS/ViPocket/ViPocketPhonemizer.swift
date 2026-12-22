import Foundation

/// Chữ đã qua `OfflineTTSTextPipeline` ⇒ các chunk token đưa vào model ViPocket.
///
/// Port vòng lặp chính + chunking + encode của `phonemize_chunks` (frontend Rust
/// `vipocket-frontend-v2.1.3`): trần kép **240 phoneme / 240 ký tự** mỗi chunk, tràn thì lùi
/// tới ranh giới câu gần nhất rồi ranh giới `,;:`, gặp dấu kết câu mà chunk đã ≥120 ký tự thì
/// cắt ngay, mỗi chunk ép kết thúc bằng dấu câu. Encode theo **unicode scalar** (vocab có dấu
/// tổ hợp U+0303; đếm theo `Character` sẽ lệch) với `add_blank`:
/// `[0, bos, 0, p1, 0, …, pk, 0, eos, 0]`.
///
/// Dấu ngoặc / ngoặc kép `" “ ” ( )` là delimiter câm: không vào phoneme, chỉ theo dõi trạng
/// thái quote để giải quyết `…`; dấu câu còn lại chỉ `.,!?;:—…`. `...` gộp thành `…` trước
/// khi tách token (bù bước normalize của bản Rust mà pipeline app không làm).
///
/// Lệch có chủ đích so với bản Rust: không trần 10.000 ký tự / ném lỗi; phoneme ngoài vocab
/// bỏ + đếm; token đơn quá dài bị cắt; chunk toàn dấu câu / rỗng ép thành chunk `"."`.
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
        ".", ",", "!", "?", ";", ":", "—", "…"
    ]
    private static let silentDelimiters: Set<String> = [
        "\"", "“", "”", "(", ")"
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
        let ellipsisText = prepared.text.replacingOccurrences(of: "...", with: "…")
        let tokens = Self.expandHyphenatedTokens(
            Self.tokenize(ellipsisText), dictionary: dictionary
        )
        let hints = tokens.map { ViPocketFrontend.classifyTokenLang($0, dictionary: dictionary) }
        let preferEnglishFlags = ViPocketFrontend.resolveHomographPreferences(
            tokens: tokens, hints: hints
        )
        let isHeading = ViPocketFrontend.isAllCapsHeading(tokens: tokens)

        var chunks: [Chunk] = []
        var words: [String] = []
        var phones: [String] = []
        var spelledOOV = 0
        var skippedTokens = 0
        var ignoredSymbols = 0
        var droppedPhonemes = 0

        func flush(count: Int? = nil) {
            let take = count ?? words.count
            guard take > 0 else { return }
            var phonemeText = Self.joinPhones(Array(phones.prefix(take)))
            var text = Self.joinPhones(Array(words.prefix(take)))
            words = Array(words.dropFirst(take))
            phones = Array(phones.dropFirst(take))
            if Self.isPunctOnly(phonemeText) {
                phonemeText = "."
                text = "."
            } else {
                phonemeText = Self.ensureTerminalPunct(phonemeText)
            }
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

        var inStraightQuote = false
        var inCurlyQuote = false

        for (index, token) in tokens.enumerated() {
            let lower = token.lowercased()
            var spokenToken = token
            var phoneText: String
            if Self.silentDelimiters.contains(token) {
                if token == "\"" {
                    inStraightQuote.toggle()
                } else if token == "“" {
                    inCurlyQuote = true
                } else if token == "”" {
                    inCurlyQuote = false
                }
                continue
            } else if let first = token.unicodeScalars.first,
                      CharacterSet.letters.contains(first) {
                let override = ViPocketFrontend.pronunciations[lower]
                let explicitSpelled = ViPocketFrontend.isExplicitSpelledAcronym(token)
                let isUpper2 = ViPocketFrontend.isASCIIUppercase(token, count: 2)
                let isUpper3 = ViPocketFrontend.isASCIIUppercase(token, count: 3)
                let isPronounceable3 = isUpper3
                    && ViPocketFrontend.pronounceableThreeLetterCaps.contains(token)
                // Mọi token 2 chữ hoa và 3 chữ hoa không đọc được đều đánh vần,
                // trừ khi cả đoạn là tiêu đề ALL-CAPS.
                let forceShortSpell = override == nil && !isHeading
                    && (isUpper2 || (isUpper3 && !isPronounceable3))
                let isSpelled = override == nil && !isPronounceable3
                    && (explicitSpelled || forceShortSpell
                        || (!isHeading && ViPocketFrontend.isAllCapsAcronym(token)))
                let isPlural = override == nil && ViPocketFrontend.isPluralAcronym(token)
                if let override {
                    phoneText = ViPocketFrontend.adaptPhonemes(
                        raw: override, sourceWord: token, isEnglish: true
                    )
                } else if isPlural {
                    let stem = String(token.dropLast())
                    let basePhones: String
                    if let stemOverride = ViPocketFrontend.pronunciations[stem.lowercased()] {
                        basePhones = ViPocketFrontend.adaptPhonemes(
                            raw: stemOverride, sourceWord: stem, isEnglish: true
                        )
                    } else {
                        basePhones = ViPocketFrontend.spellLetters(stem) ?? ""
                    }
                    phoneText = basePhones
                        + ViPocketFrontend.pluralAcronymSuffix(last: stem.last ?? "A")
                } else if isSpelled {
                    if explicitSpelled || forceShortSpell {
                        phoneText = ViPocketFrontend.spellLetters(token) ?? ""
                    } else if let found = dictionary.lookupViPocket(
                        word: token, preferEnglish: true
                    ), found.isEnglish, !found.isCommon {
                        // Token toàn hoa là từ tiếng Anh thật (HELLO) thì đọc như từ;
                        // cách đọc dính kiểu đánh vần (CEO/PDF/HDMI) thì đánh vần có khoảng trắng.
                        let adapted = ViPocketFrontend.adaptPhonemes(
                            raw: found.raw, sourceWord: token, isEnglish: true
                        )
                        let spelled = ViPocketFrontend.spellLetters(token) ?? ""
                        phoneText = ViPocketFrontend.isConcatenatedSpelling(
                            adapted: adapted, spelled: spelled
                        ) ? spelled : adapted
                    } else {
                        phoneText = ViPocketFrontend.spellLetters(token) ?? ""
                    }
                } else {
                    let preferEnglish = preferEnglishFlags[index]
                    if preferEnglish, lower == "a" {
                        // Mạo từ "a" không nhấn /ɐ/, không phải /ˈeɪ/ của chữ cái A.
                        phoneText = "ɐ"
                    } else if preferEnglish,
                              let extra = ViPocketFrontend.extraHomographs[lower] {
                        phoneText = ViPocketFrontend.adaptPhonemes(
                            raw: extra, sourceWord: token, isEnglish: true
                        )
                    } else if let found = dictionary.lookupViPocket(
                        word: token, preferEnglish: preferEnglish
                    ) {
                        phoneText = ViPocketFrontend.adaptPhonemes(
                            raw: found.raw, sourceWord: token, isEnglish: found.isEnglish
                        )
                    } else if let compound = ViPocketEnglishCompound.reading(
                        token, dictionary: dictionary
                    ) {
                        phoneText = compound
                    } else if let oov = ViPocketVietnameseSyllable.resolveNonASCIIOOV(
                        token, dictionary: dictionary
                    ) {
                        phoneText = oov
                    } else {
                        spelledOOV += 1
                        phoneText = ViPocketFrontend.spellLetters(token)
                            ?? ViPocketFrontend.spellLetters(
                                ViPocketVietnameseSyllable.stripLatinDiacritics(token)
                            ) ?? ""
                        if phoneText.isEmpty {
                            skippedTokens += 1
                            continue
                        }
                    }
                }
            } else if token == "…" {
                guard let resolved = Self.resolveEllipsis(
                    tokens: tokens, index: index, phones: phones,
                    quoteOpen: inStraightQuote || inCurlyQuote
                ) else { continue }
                spokenToken = resolved
                phoneText = resolved
            } else if Self.allowedPunct.contains(token) {
                phoneText = token
            } else {
                ignoredSymbols += 1
                continue
            }

            // Token đơn dài hơn trần chunk: cắt phoneme thay vì ném lỗi như bản Rust.
            if phoneText.unicodeScalars.count > Self.maxChunkPhonemes {
                phoneText = String(
                    String.UnicodeScalarView(phoneText.unicodeScalars.prefix(Self.maxChunkPhonemes))
                )
            }

            while !words.isEmpty,
                  Self.joinedScalarCount(phones + [phoneText]) > Self.maxChunkPhonemes
                    || (words + [spokenToken]).joined(separator: " ").count > Self.maxChunkChars {
                flush(count: splitIndex())
            }
            words.append(spokenToken)
            phones.append(phoneText)

            if ViPocketFrontend.isSentenceBreak(spokenToken),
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

    // MARK: - Gạch nối / dấu ba chấm

    /// Token gạch nối không có override / mục từ điển / cách tách từ ghép thì tách thành
    /// từng phần để xét lại từ đầu (X-quang, Áo-Hung, vô-lăng, carbon-mười);
    /// fine-tuning / Kamar-Taj / Sasuke-kun tách được từ ghép nên giữ một token.
    private static func expandHyphenatedTokens(
        _ tokens: [String],
        dictionary: SeaG2P
    ) -> [String] {
        var result: [String] = []
        for token in tokens {
            let startsWithLetter = token.unicodeScalars.first
                .map { CharacterSet.letters.contains($0) } ?? false
            if token.contains("-"), startsWithLetter,
               ViPocketFrontend.pronunciations[token.lowercased()] == nil,
               dictionary.lookupViPocket(word: token) == nil,
               ViPocketEnglishCompound.reading(token, dictionary: dictionary) == nil {
                let parts = token.split(separator: "-").map(String.init)
                if parts.count > 1 {
                    result.append(contentsOf: parts)
                    continue
                }
            }
            result.append(token)
        }
        return result
    }

    /// `…` ⇒ dấu đã giải quyết (chunk text ghi dấu này): sau dấu câu khác hoặc đầu chunk thì
    /// bỏ; trong quote ngay trước quote đóng, cuối text, trước dấu kết câu hoặc trước chữ hoa
    /// thì `.`; còn lại `,`.
    private static func resolveEllipsis(
        tokens: [String],
        index: Int,
        phones: [String],
        quoteOpen: Bool
    ) -> String? {
        guard let previousPhone = phones.last,
              !allowedPunct.contains(previousPhone) else { return nil }
        if quoteOpen, index + 1 < tokens.count,
           tokens[index + 1] == "\"" || tokens[index + 1] == "”" {
            return "."
        }
        let nextVisible = tokens.dropFirst(index + 1)
            .first { !silentDelimiters.contains($0) }
        guard let next = nextVisible else { return "." }
        if ViPocketFrontend.isSentenceBreak(next) || (next.first?.isUppercase ?? false) {
            return "."
        }
        return ","
    }

    // MARK: - Tokenize / ghép / encode

    /// Từ = chữ + dấu tổ hợp, cho phép `'` / `’` / `-` nội bộ ("fine-tuning", "don't" là một token);
    /// còn lại mỗi ký tự không khoảng trắng là một token dấu câu. Khuôn regex của bản Rust.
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

    /// Nối bằng khoảng trắng rồi dính dấu câu vào từ trước (khuôn bản Rust).
    private static func joinPhones(_ items: [String]) -> String {
        var result = items.joined(separator: " ")
        for punct in [".", ",", "!", "?", ";", ":", "…"] {
            result = result.replacingOccurrences(of: " " + punct, with: punct)
        }
        return result.trimmingCharacters(in: .whitespaces)
    }

    private static func isPunctOnly(_ phonemes: String) -> Bool {
        let trimmed = phonemes.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty
            || trimmed.allSatisfy { $0.isWhitespace || ".,!?;:—…".contains($0) }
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

    // MARK: - Golden v2.1.3 (đầu vào đã qua pipeline; đối chiếu binary Rust)
    // "Ma mà má mả mã mạ." ⇒ mˈaː mˈaː↘ mˈaː↗ mˈaː↓ mˈaːʔ↗ mˈaːʔ↓.
    //   tokens [0,1,0,39,0,22,0,28,0,24,0,3,0,39,0,22,0,28,0,24,0,18,0,3,0,39,0,22,0,28,0,24,0,19,0,3,0,39,0,22,0,28,0,24,0,20,0,3,0,39,0,22,0,28,0,24,0,21,0,19,0,3,0,39,0,22,0,28,0,24,0,21,0,20,0,5,0,2,0]
    // "Giải quyết triệt để lỗi này." ⇒ ʝˈaː↓j kwˈiɛ↗t ʈʂˈiɛʔ↓t dˈe↓ lˈoʔ↗j nˈa↘j.
    // "Anh mở laptop, kiểm tra email trước deadline rồi nói: don't worry."
    //   ⇒ ˈæɲ mˈəː↓ lˈæptɑːp, kˈiɛ↓m ʈʂˈaː ˈiːmeɪl ʈʂˈyə↗c dˈɛdlaɪn ɹˈo↘j nˈɔ↗j: dˈoʊnt wˈʌɹi.
    // "I've run and ran to hang the dim ray." ⇒ aɪv ɹˈʌn ænd ɹˈæn tuː hˈæŋ ðə dˈɪm ɹˈeɪ.
    // "Chuyển sang deep learning ngay trong hôm nay." ⇒ ʧwˈiɛ↓n ʂˈaːŋ dˈiːp lˈɜːnɪŋ ŋˈaj ʈʂˈɔŋ hˈom nˈaj.
    // "Kiểm tra APIs, PDFs và OSs." ⇒ kˈiɛ↓m ʈʂˈaː ˌeɪ pˌiː ˈaɪz, pˌiː dˌiː ˈɛfs vˈaː↘ ˌoʊ ˈɛsɪz.
    // "CEO gửi PDF, chỉ số IQ, mã PIN bản PRO."
    //   ⇒ sˌiː ˌiː ˈoʊ ɣˈy↓j pˌiː dˌiː ˈɛf, ʧˈi↓ ʂˈo↗ ˌaɪ kjˈuː, mˈaːʔ↗ pˈɪn bˈaː↓n pɹˈoʊ.
    // "Cổng HDMI và USB, chào HELLO." ⇒ kˈo↓ŋ ˌeɪʧ dˌiː ˌɛm ˈaɪ vˈaː↘ jˌuː ˌɛs bˈiː, ʧˈaː↘w həlˈoʊ.
    // "THE ART OF WAR" ⇒ θˈɛ ˈɑːɹt ʌv wˈɔːɹ.
    //   tokens [0,1,0,79,0,22,0,61,0,3,0,22,0,57,0,24,0,69,0,45,0,3,0,22,0,57,0,24,0,69,0,45,0,3,0,75,0,47,0,3,0,48,0,22,0,58,0,24,0,69,0,5,0,2,0]
    // "Anh ấy nói: \"Xin chào...\" Tôi đang nghĩ... có lẽ nên đi."
    //   chunk "Anh ấy nói: Xin chào. Tôi đang nghĩ, có lẽ nên đi."
    //   ⇒ ˈæɲ ˈəɪ↗ nˈɔ↗j: sˈin ʧˈaː↘w. tˈoj dˈaːŋ ŋˈiʔ↗, kˈɔ↗ lˈɛʔ↗ nˈen dˈi.
    // "Ống catốt chứa năm mươi microlít. Đ… đ… đau…"
    //   chunk "Ống catốt chứa năm mươi microlít. Đ, đ, đau."
    //   ⇒ ˈo↗ŋ kˈaː tˈo↗t ʧˈyə↗ nˈam mˈyəj mˈaɪkɹoʊ lˈi↗t. dˈəː, dˈəː, dˈaw.
    // "Máy X-quang, đế quốc Áo-Hung, vô-lăng, carbon-mười bốn, Kamar-Taj."
    //   chunk "Máy X quang, đế quốc Áo Hung, vô lăng, carbon mười bốn, Kamar-Taj."
    //   ⇒ mˈa↗j ˈɛks kwˈaːŋ, dˈe↗ kˈuə↗c ˈaː↗w hˈuŋ, vˈo lˈaŋ, kˈɑːɹbən mˈyə↘j bˈo↗n, kˈæmɚ tˈɑːʒ.
    // "Schönberger của José ở Café, qua Utrecht và Argyll."
    //   ⇒ skˈɑːn bˈɜːʤɚ kˈuə↓ hoʊsˈeɪ ˈəː↓ kæfˈeɪ, kwˈaː jˈuːtɹɛkt vˈaː↘ ˈɑːɹɡaɪl.
    // "Kiểm tra Vocos, Matcha và phonemizer." ⇒ kˈiɛ↓m ʈʂˈaː vˈoʊkoʊs, mˈɑːʧə vˈaː↘ fˈoʊnəmˌaɪzɚ.
}
