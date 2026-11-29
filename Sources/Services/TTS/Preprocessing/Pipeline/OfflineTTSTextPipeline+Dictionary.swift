import Foundation

/// Bước 2 của `OfflineTTSTextPipeline`: từ điển phiên âm của trình đọc (`OfflineTTSPhoneticLexicon`) tra trên **chữ gốc**.
///
/// - `.joinedWords` (NghiTTS, VieNeu — 1.3.975): chỉ từ có nối (`Kamar-Taj`, `S.H.I.E.L.D`) qua `TTSPhoneticJoinedWords` —
///   bước đọc số làm vỡ từ nối trước khi tới bước tra của engine (`S.H.1.E.L.D`, `10-Men`). Ghép lại bằng
///   `TTSPhoneticJoinedWords.assemble` (mẩu chữ đã bị cắt khoảng trắng hai đầu ⇒ trả lại một dấu cách ở chỗ nối).
/// - `.allWords` (vtts — 1.3.1041): mọi token **từ** của `TTSReplacementTokenizer`; ghép nối thẳng (runtime tự lo khoảng
///   trắng, không có bước cắt).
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
        lexicon: (any OfflineTTSPhoneticLexicon)?
    ) -> DictionarySplit {
        let whole = DictionarySplit(pieces: [TTSPhoneticJoinedWords.Piece(raw: text, reading: nil)], hits: 0)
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
