import Foundation

/// Tokenizer của model NER (BERT tiếng Trung cắt từ vựng còn 5.599 token) — chép đúng `tokenizer.json` của gói
/// `rbt4p_L2`: BertNormalizer (`clean_text` + `handle_chinese_chars`, **không** hạ chữ thường, **không** bỏ dấu) →
/// BertPreTokenizer (tách khoảng trắng, dấu câu thành token riêng) → WordPiece (`##`, tối đa 100 chữ mỗi từ, từ không
/// ghép được ⇒ cả từ là `[UNK]`) → `[CLS] … [SEP]`, cắt ở 320 token kể cả hai token đặc biệt.
///
/// Mọi thứ theo **Unicode scalar** (`str` của Python / `char` của Rust), không theo `Character` — vết tương đương chính
/// tắc của `String` làm chữ tương thích U+F900… trùng chữ thống nhất. Offset trả về là chỉ số scalar của chữ **gốc**.
/// Khớp từng id với PyTorch trên mẫu tự viết (`ner_golden.json`) được kiểm lúc nạp (`LocalNameFilterNERGate`).
struct LocalNameFilterNERTokenizer: Sendable {
    struct Encoding {
        let ids: [Int32]
        /// Cặp `[bắt đầu, kết thúc)` theo scalar của chữ gốc; `[CLS]` / `[SEP]` = `(0, 0)`.
        let offsets: [(Int, Int)]
        let scalars: [Unicode.Scalar]
    }

    static let maxLength = 320
    private static let maxWordLength = 100
    private static let continuing: [UInt32] = [0x23, 0x23]

    private let vocabulary: [[UInt32]: Int32]
    private let unkID: Int32
    private let clsID: Int32
    private let sepID: Int32

    /// `nil` khi file từ vựng sai (thiếu `[UNK]` / `[CLS]` / `[SEP]`, hoặc số dòng khác `expectedCount`).
    init?(vocabularyText: String, expectedCount: Int) {
        var table: [[UInt32]: Int32] = [:]
        var lines = vocabularyText.split(separator: "\n", omittingEmptySubsequences: false)
        if lines.last?.isEmpty == true { lines.removeLast() }
        guard lines.count == expectedCount else { return nil }
        for (index, line) in lines.enumerated() {
            table[line.unicodeScalars.map(\.value)] = Int32(index)
        }
        func id(_ token: String) -> Int32? { table[token.unicodeScalars.map(\.value)] }
        guard let unk = id("[UNK]"), let cls = id("[CLS]"), let sep = id("[SEP]") else { return nil }
        vocabulary = table
        unkID = unk
        clsID = cls
        sepID = sep
    }

    func encode(_ text: String) -> Encoding {
        let scalars = Array(text.unicodeScalars)
        let (normalized, origin) = Self.normalize(scalars)
        var ids: [Int32] = [clsID]
        var offsets: [(Int, Int)] = [(0, 0)]
        let limit = Self.maxLength - 2

        var position = 0
        let count = normalized.count
        outer: while position < count {
            while position < count, normalized[position] == 0x20 { position += 1 }
            guard position < count else { break }
            // Một "từ" của BertPreTokenizer: dấu câu đứng riêng, còn lại chạy tới khoảng trắng hoặc dấu câu kế.
            var end = position + 1
            if !Self.isPunctuation(normalized[position]) {
                while end < count, normalized[end] != 0x20, !Self.isPunctuation(normalized[end]) { end += 1 }
            }
            for piece in wordPieces(normalized[position..<end], base: position, origin: origin) {
                if ids.count - 1 >= limit { break outer }
                ids.append(piece.id)
                offsets.append((piece.start, piece.end))
            }
            position = end
        }
        ids.append(sepID)
        offsets.append((0, 0))
        return Encoding(ids: ids, offsets: offsets, scalars: scalars)
    }

    // MARK: - WordPiece

    private struct Piece {
        let id: Int32
        let start: Int
        let end: Int
    }

    private func wordPieces(_ word: ArraySlice<UInt32>, base: Int, origin: [Int]) -> [Piece] {
        let length = word.count
        let wholeStart = origin[base]
        let wholeEnd = origin[base + length - 1] + 1
        guard length <= Self.maxWordLength else { return [Piece(id: unkID, start: wholeStart, end: wholeEnd)] }
        let units = Array(word)
        var pieces: [Piece] = []
        var start = 0
        while start < length {
            var end = length
            var found: Int32?
            while start < end {
                let key = (start > 0 ? Self.continuing : []) + units[start..<end]
                if let id = vocabulary[key] {
                    found = id
                    break
                }
                end -= 1
            }
            guard let id = found else { return [Piece(id: unkID, start: wholeStart, end: wholeEnd)] }
            pieces.append(Piece(id: id, start: origin[base + start], end: origin[base + end - 1] + 1))
            start = end
        }
        return pieces
    }

    // MARK: - Chuẩn hoá (BertNormalizer)

    /// Bỏ ký tự điều khiển, khoảng trắng ⇒ dấu cách, bọc chữ Hán bằng dấu cách. `origin[i]` = chỉ số scalar gốc của
    /// scalar thứ `i` sau chuẩn hoá.
    private static func normalize(_ scalars: [Unicode.Scalar]) -> ([UInt32], [Int]) {
        var result: [UInt32] = []
        var origin: [Int] = []
        result.reserveCapacity(scalars.count + scalars.count / 2)
        origin.reserveCapacity(scalars.count + scalars.count / 2)
        for (index, scalar) in scalars.enumerated() {
            let value = scalar.value
            if value == 0 || value == 0xFFFD || isControl(scalar) { continue }
            if scalar.properties.isWhitespace {
                result.append(0x20)
                origin.append(index)
            } else if isChinese(value) {
                result.append(contentsOf: [0x20, value, 0x20])
                origin.append(contentsOf: [index, index, index])
            } else {
                result.append(value)
                origin.append(index)
            }
        }
        return (result, origin)
    }

    private static func isControl(_ scalar: Unicode.Scalar) -> Bool {
        if scalar == "\t" || scalar == "\n" || scalar == "\r" { return false }
        switch scalar.properties.generalCategory {
        case .control, .format, .unassigned, .privateUse, .surrogate: return true
        default: return false
        }
    }

    private static func isChinese(_ value: UInt32) -> Bool {
        switch value {
        case 0x4E00...0x9FFF, 0x3400...0x4DBF, 0x20000...0x2A6DF, 0x2A700...0x2B73F, 0x2B740...0x2B81F,
             0x2B820...0x2CEAF, 0xF900...0xFAFF, 0x2F800...0x2FA1F:
            return true
        default:
            return false
        }
    }

    private static func isPunctuation(_ value: UInt32) -> Bool {
        switch value {
        case 33...47, 58...64, 91...96, 123...126: return true
        default: break
        }
        guard let scalar = Unicode.Scalar(value) else { return false }
        switch scalar.properties.generalCategory {
        case .connectorPunctuation, .dashPunctuation, .openPunctuation, .closePunctuation, .initialPunctuation,
             .finalPunctuation, .otherPunctuation:
            return true
        default:
            return false
        }
    }
}
