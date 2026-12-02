import Foundation

/// Bước 2 của `OfflineTTSTextPipeline`: từ điển phiên âm của trình đọc (`OfflineTTSPhoneticLexicon`) tra trên **chữ gốc**.
///
/// - `.joinedWords` (NghiTTS, VieNeu — 1.3.975): chỉ từ có nối (`Kamar-Taj`, `S.H.I.E.L.D`) qua `TTSPhoneticJoinedWords` —
///   bước đọc số làm vỡ từ nối trước khi tới bước tra của engine (`S.H.1.E.L.D`, `10-Men`). Ghép lại bằng
///   `TTSPhoneticJoinedWords.assemble` (mẩu chữ đã bị cắt khoảng trắng hai đầu ⇒ trả lại một dấu cách ở chỗ nối).
/// - `.allWords` (vtts — 1.3.1041): mọi token **từ** của `TTSReplacementTokenizer`; ghép nối thẳng (runtime tự lo khoảng
///   trắng, không có bước cắt).
///
/// **Từ điển phiên âm chung** (1.3.1213, `TTSToolPhoneticDictionary.commonTool`): tra thêm trên **mọi** token từ (khoá giữ
/// dấu như vtts) ở cả hai phạm vi — chỉ khi từ điển riêng của trình đọc **không** có mục cho từ đó (riêng thắng chung, kể cả
/// mục riêng chỉ được bước mã hoá áp). Bảng chung rỗng / tắt ⇒ đường cũ y nguyên.
extension OfflineTTSTextPipeline {
    struct DictionarySplit {
        let pieces: [TTSPhoneticJoinedWords.Piece]
        /// Số từ khớp từ điển (mẩu có `reading`).
        let hits: Int
    }

    /// Cắt `text` quanh các từ có trong từ điển. Không từ nào khớp (hoặc bảng rỗng) ⇒ một mẩu chữ duy nhất.
    static func dictionaryPieces(
        of text: String,
        profile: OfflineTTSTextProfile,
        lexicon: (any OfflineTTSPhoneticLexicon)?,
        common: [String: String] = [:]
    ) -> DictionarySplit {
        let whole = DictionarySplit(pieces: [TTSPhoneticJoinedWords.Piece(raw: text, reading: nil)], hits: 0)
        if !common.isEmpty {
            return piecesWithCommon(of: text, profile: profile, lexicon: lexicon, common: common)
        }
        guard let lexicon, !lexicon.entries.isEmpty else { return whole }
        switch profile.dictionary.scope {
        case .joinedWords:
            guard let pieces = TTSPhoneticJoinedWords.pieces(of: text, reading: { lexicon.reading(of: $0) }) else {
                return whole
            }
            return DictionarySplit(pieces: pieces, hits: pieces.filter { $0.reading != nil }.count)
        case .allWords:
            var pieces: [TTSPhoneticJoinedWords.Piece] = []
            var pending = ""
            var hits = 0
            for token in TTSReplacementTokenizer.tokens(in: text) {
                guard token.kind == .word,
                      let reading = lexicon.reading(of: token.text),
                      !reading.isEmpty else {
                    pending += token.text
                    continue
                }
                if !pending.isEmpty {
                    pieces.append(TTSPhoneticJoinedWords.Piece(raw: pending, reading: nil))
                    pending = ""
                }
                pieces.append(TTSPhoneticJoinedWords.Piece(raw: token.text, reading: reading))
                hits += 1
            }
            if !pending.isEmpty { pieces.append(TTSPhoneticJoinedWords.Piece(raw: pending, reading: nil)) }
            return hits == 0 ? whole : DictionarySplit(pieces: pieces, hits: hits)
        }
    }

    /// Một lượt qua mọi token từ: mục riêng (`.joinedWords` ⇒ chỉ từ có nối, như đường cũ; `.allWords` ⇒ mọi từ), rồi mục
    /// chung cho từ mà từ điển riêng không có. Cách đọc cắt khoảng trắng hai đầu như `TTSPhoneticJoinedWords.pieces`.
    private static func piecesWithCommon(
        of text: String,
        profile: OfflineTTSTextProfile,
        lexicon: (any OfflineTTSPhoneticLexicon)?,
        common: [String: String]
    ) -> DictionarySplit {
        var pieces: [TTSPhoneticJoinedWords.Piece] = []
        var pending = ""
        var hits = 0
        for token in TTSReplacementTokenizer.tokens(in: text) {
            var reading: String?
            if token.kind == .word {
                let own = lexicon?.reading(of: token.text)
                switch profile.dictionary.scope {
                case .joinedWords: reading = TTSPhoneticJoinedWords.isJoined(token.text) ? own : nil
                case .allWords: reading = own
                }
                if reading == nil, own == nil {
                    reading = common[TTSToolPhoneticDictionary.normalizedKey(token.text)]
                }
            }
            guard let value = reading?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
                pending += token.text
                continue
            }
            if !pending.isEmpty {
                pieces.append(TTSPhoneticJoinedWords.Piece(raw: pending, reading: nil))
                pending = ""
            }
            pieces.append(TTSPhoneticJoinedWords.Piece(raw: token.text, reading: value))
            hits += 1
        }
        if !pending.isEmpty { pieces.append(TTSPhoneticJoinedWords.Piece(raw: pending, reading: nil)) }
        guard hits > 0 else {
            return DictionarySplit(pieces: [TTSPhoneticJoinedWords.Piece(raw: text, reading: nil)], hits: 0)
        }
        return DictionarySplit(pieces: pieces, hits: hits)
    }

    /// Bước 5: ghép kết quả từng mẩu theo cách của phạm vi từ điển.
    static func assemble(
        _ split: DictionarySplit,
        outputs: [String],
        scope: OfflineTTSTextProfile.DictionaryScope
    ) -> String {
        guard split.hits > 0 else { return outputs.first ?? "" }
        switch scope {
        case .joinedWords: return TTSPhoneticJoinedWords.assemble(split.pieces, outputs: outputs)
        case .allWords: return outputs.joined()
        }
    }
}
