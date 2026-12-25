import Foundation

/// Những chương AI được xem trong một lượt hỏi: tới hết chương đang đọc, cộng các chương người dùng **nhắc thẳng** trong
/// câu hỏi (anh Bửu duyệt 2026-12-25). Chặn ở tầng công cụ nên AI không thể lỡ để lộ nội dung phía sau.
struct AIReadingScope: Sendable, Equatable {
    let currentChapterIndex: Int
    /// Khoảng chương (chỉ số từ 0) nhắc thẳng trong câu hỏi.
    private let requested: [ClosedRange<Int>]

    init(currentChapterIndex: Int, question: String) {
        self.currentChapterIndex = currentChapterIndex
        self.requested = Self.requestedRanges(in: question, currentChapterIndex: currentChapterIndex)
    }

    func allows(_ chapterIndex: Int) -> Bool {
        chapterIndex >= 0 && (chapterIndex <= currentChapterIndex || requested.contains { $0.contains(chapterIndex) })
    }

    private static let wholeBookPhrases = ["cả truyện", "toàn truyện", "toàn bộ truyện", "hết truyện", "spoil"]
    private static let nextChapterPhrases = ["chương sau", "chương tiếp", "chương kế"]
    /// "chương 120", "ch.120", "chương 100-130", "chương 100 đến 130".
    private static let chapterPattern = try? NSRegularExpression(
        pattern: #"\b(?:chương|chuong|chapter|ch)[\s.]*(\d{1,6})(?:\s*(?:-|–|đến|tới|den|toi)\s*(?:(?:chương|chuong|chapter|ch)[\s.]*)?(\d{1,6}))?"#,
        options: .caseInsensitive
    )

    private static func requestedRanges(in question: String, currentChapterIndex: Int) -> [ClosedRange<Int>] {
        // Bàn phím có thể gõ dấu tổ hợp ⇒ dựng sẵn rồi mới so.
        let text = question.precomposedStringWithCanonicalMapping.lowercased()
            .components(separatedBy: .newlines).filter { !isDownloadOnly($0) }.joined(separator: "\n")
        if wholeBookPhrases.contains(where: text.contains) { return [0...Int.max] }
        var ranges: [ClosedRange<Int>] = []
        if nextChapterPhrases.contains(where: text.contains) {
            ranges.append((currentChapterIndex + 1)...(currentChapterIndex + 1))
        }
        let whole = NSRange(text.startIndex..., in: text)
        for match in chapterPattern?.matches(in: text, range: whole) ?? [] {
            guard let first = number(match, 1, in: text), first > 0 else { continue }
            let last = number(match, 2, in: text) ?? first
            ranges.append((min(first, last) - 1)...(max(first, last) - 1))
        }
        return ranges.filter { $0.lowerBound >= 0 }
    }

    /// "Tải chương 120 đến 130" chỉ là nhờ tải, không phải hỏi nội dung ⇒ không mở khoá các chương đó. Kèm lời hỏi / nhờ đọc
    /// ("tải chương 120 rồi tóm tắt") thì vẫn mở.
    private static func isDownloadOnly(_ line: String) -> Bool {
        let words = Set(line.components(separatedBy: CharacterSet.alphanumerics.inverted))
        guard words.contains("tải") || words.contains("download") else { return false }
        return !line.contains("?") && words.isDisjoint(with: contentWords)
    }

    private static let contentWords: Set<String> = [
        "tóm", "đọc", "kể", "nói", "hỏi", "gì", "ai", "sao", "nào", "phân", "dịch", "giải", "tìm", "so", "trả"
    ]

    private static func number(_ match: NSTextCheckingResult, _ group: Int, in text: String) -> Int? {
        Range(match.range(at: group), in: text).flatMap { Int(text[$0]) }
    }
}
