import Foundation

public struct TTSLineEntry: Sendable {
    public let lineId: Int
    public let originalText: String
    public let translatedText: String
    public let spans: [TranslationSpan]

    public init(lineId: Int, originalText: String, translatedText: String, spans: [TranslationSpan] = []) {
        self.lineId = lineId
        self.originalText = originalText
        self.translatedText = translatedText
        self.spans = spans
    }
}

enum TTSParagraphBuilder {
    static func buildFromEntries(
        _ entries: [TTSLineEntry],
        chunkLength: Int
    ) -> [TTSParagraph] {
        let maximumLength = max(chunkLength, 10)
        return entries.flatMap { entry in
            chunks(for: entry, maximumLength: maximumLength)
        }
        // Chunk không có chữ/số nào (dòng `***`, `---`, chỉ dấu câu) bị **bỏ hẳn** thay vì đi tiếp
        // xuống engine. Trước đây nó vẫn thành một item phát: `PiperTTSService` nhận ra không đọc được
        // rồi trả một WAV im lặng dài bằng khoảng nghỉ, nên người nghe gặp một khoảng ngắt vô nghĩa và
        // hàng đợi vẫn phải dựng/huỷ một `AVAudioPlayer` cho nó. Bỏ ở đây là chỗ sớm nhất còn biết
        // ngữ cảnh chunk, và `paragraphIndex` của các chunk còn lại không đổi vì nó là id dòng gốc.
        .filter { !PiperTTSService.isUnspeakable($0.text) }
    }

    private static func chunks(
        for entry: TTSLineEntry,
        maximumLength: Int
    ) -> [TTSParagraph] {
        let textToUse = entry.translatedText
        guard textToUse.utf16.count > maximumLength else {
            let relativeRange = NSRange(location: 0, length: textToUse.utf16.count)
            let srcRange = mapSourceRange(
                translatedRange: relativeRange,
                originalText: entry.originalText,
                translatedText: textToUse,
                spans: entry.spans
            )
            // AppLogger.shared.logTTSVerbose("🔊 [TTSParagraphBuilder] Short Chunk (Line \(entry.lineId), len=\(textToUse.count)): '\(textToUse.prefix(20))...' | relativeRange=\(relativeRange)")
            return [TTSParagraph(
                text: textToUse,
                range: relativeRange,
                paragraphIndex: entry.lineId,
                sourceRange: srcRange,
                boundaryKind: .paragraphEnd
            )]
        }

        let characters = Array(textToUse)
        var utf16Offsets = [Int](repeating: 0, count: characters.count + 1)
        for index in characters.indices {
            utf16Offsets[index + 1] = utf16Offsets[index] + characters[index].utf16.count
        }

        let sentenceMarks: Set<Character> = [".", "!", "?", "。", "！", "？"]
        let clauseMarks: Set<Character> = [",", "，", ";", "；", ":", "：", "、"]
        var rawChunks: [(text: String, range: NSRange, srcRange: NSRange)] = []
        var start = 0

        while start < characters.count {
            var end = start
            while end < characters.count,
                  utf16Offsets[end + 1] - utf16Offsets[start] <= maximumLength {
                end += 1
            }
            if end == start { end += 1 }

            if end < characters.count {
                let candidates = start..<end
                // Chỉ dấu có khoảng trắng / dấu đóng phía sau mới là chỗ cắt (`TTSPunctuationBoundary`, 1.3.919).
                if let position = candidates.reversed().first(where: {
                    sentenceMarks.contains(characters[$0]) && TTSPunctuationBoundary.isBoundary(at: $0, in: characters)
                }) {
                    end = position + 1
                } else if let position = candidates.reversed().first(where: {
                    clauseMarks.contains(characters[$0]) && TTSPunctuationBoundary.isBoundary(at: $0, in: characters)
                }) {
                    end = position + 1
                } else if let position = candidates.reversed().first(where: {
                    // Không cắt giữa số `<n>` có dấu cách hẹp ngăn hàng nghìn ("120 000 000", 1.3.1249): ký tự đó là
                    // khoảng trắng với `isWhitespace` nhưng không ngắt dòng — cắt ở đây giọng đọc nhận hai số rời.
                    characters[$0].isWhitespace && characters[$0] != QuickTranslationNumberGrouping.separator
                }) {
                    end = position + 1
                }
            }

            let raw = String(characters[start..<end])
            let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                let leading = raw.prefix(while: { $0.isWhitespace }).utf16.count
                let relativeRange = NSRange(
                    location: utf16Offsets[start] + leading,
                    length: text.utf16.count
                )
                let srcRange = mapSourceRange(
                    translatedRange: relativeRange,
                    originalText: entry.originalText,
                    translatedText: textToUse,
                    spans: entry.spans
                )
                // AppLogger.shared.logTTSVerbose("🔊 [TTSParagraphBuilder] Chunk (Line \(entry.lineId), len=\(text.count)): '\(text.prefix(20))...' | relativeRange=\(relativeRange)")
                rawChunks.append((text: text, range: relativeRange, srcRange: srcRange))
            }

            start = end
            while start < characters.count, characters[start].isWhitespace {
                start += 1
            }
        }

        return rawChunks.enumerated().map { idx, item in
            let isLast = (idx == rawChunks.count - 1)
            let kind: TTSBoundaryKind = isLast ? .paragraphEnd : .technicalChunk
            return TTSParagraph(
                text: item.text,
                range: item.range,
                paragraphIndex: entry.lineId,
                sourceRange: item.srcRange,
                boundaryKind: kind
            )
        }
    }

    private static func mapSourceRange(
        translatedRange: NSRange,
        originalText: String,
        translatedText: String,
        spans: [TranslationSpan]
    ) -> NSRange {
        guard !originalText.isEmpty else { return NSRange(location: 0, length: 0) }
        guard originalText != translatedText else { return translatedRange }

        let overlappingSpans = spans.filter {
            NSIntersectionRange($0.translatedRange, translatedRange).length > 0
        }
        if !overlappingSpans.isEmpty {
            let start = overlappingSpans.map(\.originalLocation).min() ?? 0
            let end = overlappingSpans.map { $0.originalLocation + $0.originalLength }.max() ?? start
            let range = NSRange(location: start, length: max(0, end - start))
            if range.location >= 0 && NSMaxRange(range) <= (originalText as NSString).length {
                return range
            }
        }

        let transLength = max(1, (translatedText as NSString).length)
        let origLength = max(1, (originalText as NSString).length)
        let ratio = Double(translatedRange.location) / Double(transLength)
        let loc = min(Int((ratio * Double(origLength)).rounded()), max(0, origLength - 1))
        let lenRatio = Double(translatedRange.length) / Double(transLength)
        let len = max(1, min(Int((lenRatio * Double(origLength)).rounded()), max(1, origLength - loc)))
        return NSRange(location: loc, length: len)
    }
}
