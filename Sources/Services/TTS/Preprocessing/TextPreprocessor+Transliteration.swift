import Foundation

/// Phiên âm từng token Anh / Nhật của bước mã hoá NghiTTS (`encodeForPiper`) — tách khỏi `TextPreprocessor.swift` (baseline
/// dòng chỉ được giảm) khi thêm luật tên viết hoa kiểu Nhật.
///
/// ## Luật tên viết hoa (như `TTSJapaneseTextTransliterator` của vtts / Siri / tiện ích và VieNeu)
/// Bộ chấm điểm `ForeignScriptClassifier` cố ý nghiêng về tiếng Anh cho từ viết thường nên tên "Uzumaki", "Kushina",
/// "Sasuke" (1 / 4 điểm) bị đọc theo luật tiếng Anh. NghiTTS nay nhận thêm `VieNeuJapaneseNameReader.reads` (hoa đầu, ≥ 4
/// chữ, cắt hết thành âm tiết romaji, không phải âm tiết Việt, không thuộc 507 từ tiếng Anh giống romaji). Bước mã hoá hạ
/// chữ thường cả đoạn **trước** khi duyệt token ⇒ tên được nhận trên chữ còn hoa (`capitalizedJapaneseNames`) rồi tra lại
/// theo khoá thường; tên xuất hiện viết hoa ở đâu đó trong đoạn thì mọi chỗ của nó trong đoạn đều đọc kiểu Nhật.
extension TextPreprocessor {
    /// Khoá (gấp dấu, chữ thường — đúng kiểu khoá của `transliterateToken`) của mọi mẩu tên kiểu Nhật viết hoa trong `text`;
    /// mẩu = phần của token tách ở `-` / `.` ("Sasuke-kun" xét "Sasuke" và "kun").
    static func capitalizedJapaneseNames(in text: String) -> Set<String> {
        let source = text as NSString
        var names: Set<String> = []
        for match in PreprocessorRegex.token.matches(in: text, options: [], range: NSRange(location: 0, length: source.length)) {
            let token = source.substring(with: match.range)
            for piece in token.split(whereSeparator: { $0 == "-" || $0 == "." }) {
                let word = String(piece)
                // Luật tên chỉ nhận chữ không dấu ⇒ gấp ā ī ū ē ō trước (như `TTSJapaneseTextTransliterator`).
                guard word.count >= 4, VieNeuJapaneseNameReader.reads(VieNeuJapanesePreprocessor.foldMacrons(word)) else { continue }
                names.insert(word.folding(options: .diacriticInsensitive, locale: nil).lowercased())
            }
        }
        return names
    }

    func transliterateToken(_ token: String, config: PreprocessorRuntimeConfig, japaneseNames: Set<String>) -> String {
        guard config.transliteratesTokens else { return token }
        let english = config.transliterationEnabled, japanese = config.japaneseTransliterationEnabled

        let folded = token.folding(options: .diacriticInsensitive, locale: nil)
        let cacheKey = folded.lowercased(), longVowel = ForeignScriptClassifier.hasHepburnLongVowel(token)  // ō bị gấp ở trên
        // Khoá tra từ điển **giữ dấu** (1.3.1211, `PhoneticDictionaryKey`): mục "ban" không đọc thay "bàn". Phiên âm Anh / Nhật
        // vẫn chạy trên `cacheKey` đã gấp dấu.
        let dictionaryKey = PhoneticDictionaryKey.normalized(token)
        // Tên kiểu Nhật viết hoa (cả token hoặc một phần của từ nối) ⇒ đọc kiểu Nhật dù bộ chấm điểm chưa đủ điểm.
        let isName: (String) -> Bool = { japanese && japaneseNames.contains($0) }
        let nameHit = isName(cacheKey) || cacheKey.split(whereSeparator: { $0 == "-" || $0 == "." }).contains { isName(String($0)) }
        // Kết quả phụ thuộc hai công tắc Anh / Nhật (1.3.973), nguyên âm dài của token gốc (1.3.1136) và việc token là tên
        // viết hoa trong đoạn (1.3.1161) ⇒ khoá đệm mang cả bốn.
        // Đệm theo khoá giữ dấu: hai token chỉ khác dấu có thể khác mục từ điển.
        let storeKey = (nameHit ? "n|" : "") + (longVowel ? "ō|" : "")
            + (english && japanese ? dictionaryKey : (english ? "e|" : "j|") + dictionaryKey)

        if let cached = transliterationCache[storeKey] {
            return cached
        }

        // Tiếng Nhật trước (khi bật), còn lại theo luật tiếng Anh (khi bật); tắt cả hai nhánh của từ đó ⇒ giữ nguyên.
        func reading(of word: String) -> (text: String, isJapanese: Bool) {
            if japanese, JapaneseTransliterator.isJapaneseRomaji(word) || isName(word) {
                return (JapaneseTransliterator.transliterateRomaji(word), true)
            }
            return (english ? EnglishPhonemeTransliterator.transliterate(word) : word, false)
        }

        let transliterated: String
        if config.dictionaryReplacementEnabled, let dictMatch = lookupWord(dictionaryKey) {
            transliterated = dictMatch
        } else if japanese, JapaneseTransliterator.isJapaneseRomaji(cacheKey, hadLongVowel: longVowel) || isName(cacheKey) {
            transliterated = JapaneseTransliterator.transliterateRomaji(cacheKey)
        } else if cacheKey.contains("-") || cacheKey.contains(".") {
            // Gạch nối cạnh một phần đọc kiểu Nhật thành dấu cách — phiên âm Nhật không mang "-" (1.3.1178, anh Bửu: "đảm
            // bảo đừng có dấu gạch nối"): "sasuke-kun" → "xa xu kê kun". Dấu chấm, và gạch nối giữa hai phần không phải
            // tiếng Nhật, giữ như cũ.
            enum Piece { case part(String, isJapanese: Bool), separator(Character) }
            var pieces: [Piece] = []
            var currentPart = ""
            func flushPart() {
                guard !currentPart.isEmpty else { return }
                if VietnameseWordChecker.isVietnameseWord(currentPart) {
                    pieces.append(.part(currentPart, isJapanese: false))
                } else {
                    let read = reading(of: currentPart)
                    pieces.append(.part(read.text, isJapanese: read.isJapanese))
                }
                currentPart = ""
            }
            for char in cacheKey {
                if char == "-" || char == "." {
                    flushPart()
                    pieces.append(.separator(char))
                } else {
                    currentPart.append(char)
                }
            }
            flushPart()
            func isJapanesePart(at index: Int) -> Bool {
                guard pieces.indices.contains(index), case .part(_, let isJapanese) = pieces[index] else { return false }
                return isJapanese
            }
            transliterated = pieces.indices.map { index -> String in
                switch pieces[index] {
                case .part(let text, _):
                    return text
                case .separator(let char):
                    let nextToJapanese = isJapanesePart(at: index - 1) || isJapanesePart(at: index + 1)
                    return char == "-" && nextToJapanese ? " " : String(char)
                }
            }.joined()
        } else if english {
            transliterated = EnglishPhonemeTransliterator.transliterate(cacheKey)
        } else {
            return token
        }

        storeTransliteration(transliterated, for: storeKey)
        return transliterated
    }
}
