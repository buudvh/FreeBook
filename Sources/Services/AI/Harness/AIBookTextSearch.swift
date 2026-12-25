import Foundation

/// Tìm chữ trong các chương **đã tải** của một truyện — dùng chung cho lệnh `/find` và công cụ tìm của AI.
enum AIBookTextSearch {
    struct ChapterHit: Sendable {
        let chapterIndex: Int
        /// Số lần xuất hiện của mọi từ khoá trong chương.
        let count: Int
        /// Từ khoá gặp đầu tiên và câu chứa nó (chữ gốc như Reader hiện).
        let term: String
        let sentence: String
    }

    struct Outcome: Sendable {
        let hits: [ChapterHit]
        let scannedChapters: Int
        /// Số chương có từng từ khoá.
        let chapterCounts: [String: Int]
    }

    /// `throughChapterIndex`: chỉ xét tới hết chương này (`nil` = mọi chương đã tải).
    static func search(
        bookId: String,
        terms: [String],
        throughChapterIndex: Int? = nil,
        convertsTraditional: Bool
    ) async -> Outcome {
        var chapters = await AIBookDataInspector.shared.fetchDownloadedChapters(bookId: bookId)
        if let last = throughChapterIndex { chapters = chapters.filter { $0.index <= last } }
        var hits: [ChapterHit] = []
        var chapterCounts: [String: Int] = [:]
        for chapter in chapters {
            guard !Task.isCancelled else { break }
            guard let content = try? await BookBinManager.shared.readChapterContent(
                bookId: bookId, offset: chapter.offset, length: chapter.length
            ) else { continue }
            let text = ChineseTextPipeline.convert(content, converts: convertsTraditional)
            var total = 0
            var first: (range: Range<String.Index>, term: String)?
            for term in terms {
                let ranges = occurrences(of: term, in: text)
                guard let range = ranges.first else { continue }
                total += ranges.count
                chapterCounts[term, default: 0] += 1
                if first.map({ range.lowerBound < $0.range.lowerBound }) ?? true { first = (range, term) }
            }
            if let first {
                hits.append(ChapterHit(
                    chapterIndex: chapter.index, count: total, term: first.term, sentence: sentence(around: first.range, in: text)
                ))
            }
        }
        return Outcome(hits: hits, scannedChapters: chapters.count, chapterCounts: chapterCounts)
    }

    static func occurrences(of term: String, in text: String) -> [Range<String.Index>] {
        guard !term.isEmpty else { return [] }
        var result: [Range<String.Index>] = []
        var start = text.startIndex
        while let range = text.range(of: term, options: .caseInsensitive, range: start..<text.endIndex) {
            result.append(range)
            start = range.upperBound
        }
        return result
    }

    private static let sentenceEnds: Set<Character> = ["。", "！", "？", "!", "?", "；", ";", "…"]
    private static let maxSentenceSide = 80

    /// Câu chứa `range`: dừng ở dấu hết câu hoặc xuống dòng, mỗi bên tối đa `maxSentenceSide` chữ.
    static func sentence(around range: Range<String.Index>, in text: String) -> String {
        var start = range.lowerBound
        for _ in 0..<maxSentenceSide where start > text.startIndex {
            let previous = text.index(before: start)
            if text[previous].isNewline || sentenceEnds.contains(text[previous]) { break }
            start = previous
        }
        var end = range.upperBound
        for _ in 0..<maxSentenceSide where end < text.endIndex {
            if text[end].isNewline { break }
            let isEnd = sentenceEnds.contains(text[end])
            end = text.index(after: end)
            if isEnd { break }
        }
        return text[start..<end].trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
