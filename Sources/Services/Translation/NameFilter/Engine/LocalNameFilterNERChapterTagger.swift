import Foundation

/// Chạy model NER (`LocalNameFilterNERModel`) trên một chương — cùng cách chia khúc như `run_novel` của bản tham chiếu
/// (`Docs/Plans/ner-tools/run_ourner.py`): bỏ dòng tên chương, mỗi dòng thêm `。` nếu chưa kết thúc bằng dấu câu, nối các
/// dòng thành khúc ≤ 308 chữ (320 − 12 chừa token đặc biệt và hao phí tokenizer) rồi cho model. Khác bản Python một chỗ:
/// dòng dài hơn 308 chữ được **cắt ở dấu kết câu** (Python để tokenizer cắt cụt cuối dòng).
///
/// Kết quả là bảng địa danh / tổ chức → số lần theo chương (tên người **không** lấy — hợp chỉ thêm ORG / LOC), từ đã
/// làm sạch như `clean_nertok.py`: bỏ chữ không phải chữ Hán ở hai đầu, ≥ 2 chữ, bên trong chỉ chữ Hán hoặc `·`.
enum LocalNameFilterNERChapterTagger {
    private static let limit = LocalNameFilterNERTokenizer.maxLength - 12
    private static let sentenceEnds: Set<Character> = ["。", "！", "？", "；", "…", "”", "」", "』", "）", ")", "!", "?"]

    /// `nil` khi task bị huỷ giữa chừng (xét mỗi khúc).
    static func tally(of text: String, model: LocalNameFilterNERModel) -> [LocalNameFilterWord: LocalNameFilterLACCounts.Tally]? {
        var result: [LocalNameFilterWord: LocalNameFilterLACCounts.Tally] = [:]
        for chunk in chunks(of: text) {
            if Task.isCancelled { return nil }
            for span in model.spans(of: chunk) {
                let category: LocalNameFilter.Category
                switch span.kind {
                case .place: category = .place
                case .organization: category = .organization
                case .person: continue
                }
                guard let word = cleanedWord(chunk, span.start, span.end) else { continue }
                result[word, default: LocalNameFilterLACCounts.Tally()][category] += 1
            }
        }
        return result
    }

    /// Các khúc của chương (≤ `limit` chữ).
    static func chunks(of text: String) -> [String] {
        var chunks: [String] = []
        var current = ""
        var currentCount = 0
        for rawLine in text.split(omittingEmptySubsequences: true, whereSeparator: { $0 == "\n" || $0 == "\r\n" || $0 == "\r" }) {
            if LocalNameFilterLACChapterTagger.isChapterHeading(rawLine) { continue }
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            for piece in pieces(of: line) {
                let size = piece.unicodeScalars.count
                if currentCount > 0, currentCount + size > limit {
                    chunks.append(current)
                    current = ""
                    currentCount = 0
                }
                current += piece
                currentCount += size
            }
        }
        if currentCount > 0 { chunks.append(current) }
        return chunks
    }

    /// Một dòng ⇒ một hoặc nhiều mẩu, mỗi mẩu kết thúc bằng dấu kết câu và dài ≤ `limit` (dòng ngắn: cả dòng).
    private static func pieces(of line: String) -> [String] {
        let terminated = endsSentence(line) ? line : line + "。"
        guard terminated.unicodeScalars.count > limit else { return [terminated] }
        var result: [String] = []
        var current = ""
        var currentCount = 0
        for character in terminated {
            let size = character.unicodeScalars.count
            if currentCount + size > limit, currentCount > 0 {
                result.append(current + (endsSentence(current) ? "" : "。"))
                current = ""
                currentCount = 0
            }
            current.append(character)
            currentCount += size
            if sentenceEnds.contains(character), currentCount >= limit / 2 {
                result.append(current)
                current = ""
                currentCount = 0
            }
        }
        if !current.isEmpty { result.append(current + (endsSentence(current) ? "" : "。")) }
        return result
    }

    private static func endsSentence(_ text: String) -> Bool {
        guard let last = text.last else { return false }
        return sentenceEnds.contains(last)
    }

    /// `clean_nertok.py`: bỏ chữ không phải Hán (U+4E00–9FFF) ở hai đầu; ≥ 2 chữ; bên trong chỉ chữ Hán hoặc `·`.
    private static func cleanedWord(_ chunk: String, _ start: Int, _ end: Int) -> LocalNameFilterWord? {
        let scalars = Array(chunk.unicodeScalars)
        guard start >= 0, end <= scalars.count, start < end else { return nil }
        var low = start
        var high = end
        while low < high, !isHan(scalars[low]) { low += 1 }
        while high > low, !isHan(scalars[high - 1]) { high -= 1 }
        guard high - low >= 2 else { return nil }
        let body = scalars[low..<high]
        guard body.allSatisfy({ isHan($0) || $0.value == 0xB7 }) else { return nil }
        return LocalNameFilterWord(body)
    }

    private static func isHan(_ scalar: Unicode.Scalar) -> Bool {
        (0x4E00...0x9FFF).contains(scalar.value)
    }
}
