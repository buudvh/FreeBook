import Foundation

/// Chữ đem đọc của một dòng phụ đề.
enum VideoDubbingScript {
    /// `nil` = không đọc: chỉ có tả tiếng động / nốt nhạc, lặp dòng ngay trước, hoặc còn là chữ Hán chưa dịch.
    static func text(at index: Int, in cues: [VideoSubtitleCue]) -> String? {
        let cue = cues[index]
        if index > 0 {
            let previous = cues[index - 1]
            if previous.text == cue.text, cue.start - previous.end < 0.3 { return nil }
        }
        if cue.translation == nil, TranslateUtils.containsChinese(cue.displayText) { return nil }
        return cleaned(cue.translation ?? cue.displayText)
    }

    private static func cleaned(_ raw: String) -> String? {
        var text = raw.replacingOccurrences(
            of: "\\[[^\\]]*\\]|\\([^)]*\\)|（[^）]*）|【[^】]*】|[♪♫#]", with: " ", options: .regularExpression
        )
        text = text.replacingOccurrences(of: "(?m)^\\s*[-–—]\\s*", with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.contains(where: { $0.isLetter || $0.isNumber }) else { return nil }
        return text
    }
}
