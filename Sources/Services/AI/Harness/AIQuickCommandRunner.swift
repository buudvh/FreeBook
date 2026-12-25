import Foundation

/// Chạy lệnh nhanh của Trợ lý AI trên máy, trả câu trả lời dạng Markdown (link chương theo `AIChapterLink`).
enum AIQuickCommandRunner {
    private static let maxListedChapters = 40
    private static let maxListedOverlaps = 40

    static func run(
        _ command: AIQuickCommand,
        bookId: String,
        translates: Bool,
        convertsTraditional: Bool
    ) async -> String {
        switch command {
        case .translate(let text): return translate(text, bookId: bookId)
        case .find(let term):
            return await find(term, bookId: bookId, translates: translates, convertsTraditional: convertsTraditional)
        case .names: return names(bookId: bookId)
        }
    }

    // MARK: - /qt

    private static func translate(_ text: String, bookId: String) -> String {
        guard !text.isEmpty else { return "Gõ câu chữ Hán ngay sau `/qt`, ví dụ: `/qt 他望向远方`." }
        guard TranslateUtils.containsChinese(text) else { return "Không thấy chữ Hán nào để dịch." }
        let options = ChineseTextPipeline.Options(converts: true, translates: true, dictionaryBookId: bookId)
        return text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { ChineseTextPipeline.content($0, options) }
            .joined(separator: "\n")
    }

    // MARK: - /find

    private static func find(
        _ term: String, bookId: String, translates: Bool, convertsTraditional: Bool
    ) async -> String {
        guard !term.isEmpty else { return "Gõ tên cần tìm ngay sau `/find`, ví dụ: `/find Tô Uyển`." }
        let forms = await AIBookTermResolver.chineseForms(of: term, bookId: bookId)
        // Truyện tiếng Việt thì chính chữ đã gõ nằm trong nội dung ⇒ luôn tìm kèm.
        let terms = forms.contains(term) ? forms : forms + [term]
        let outcome = await AIBookTextSearch.search(bookId: bookId, terms: terms, convertsTraditional: convertsTraditional)
        guard outcome.scannedChapters > 0 else {
            return "Truyện này chưa tải chương nào. `/find` chỉ tìm trong chương đã tải."
        }
        guard !outcome.hits.isEmpty else {
            let guess = forms.isEmpty
                ? "Không tra được chữ Hán của tên này, thử gõ thẳng chữ Hán."
                : "Đã thử: \(forms.prefix(6).joined(separator: ", "))."
            return "Không thấy “\(escape(term))” trong \(outcome.scannedChapters) chương đã tải. \(guess)"
        }

        let found = terms.filter { outcome.chapterCounts[$0] != nil }
            .sorted { (outcome.chapterCounts[$0] ?? 0) > (outcome.chapterCounts[$1] ?? 0) }
        let written = found.filter { $0 != term }.prefix(4).joined(separator: ", ")
        let equals = written.isEmpty ? "" : " = \(written)"
        var lines = ["“\(escape(term))”\(equals), có trong **\(outcome.hits.count)** chương đã tải"]
        let options = ChineseTextPipeline.Options(
            converts: convertsTraditional, translates: translates, dictionaryBookId: bookId
        )
        for hit in outcome.hits.prefix(maxListedChapters) {
            guard !Task.isCancelled else { break }
            let times = hit.count > 1 ? " (\(hit.count) lần)" : ""
            lines.append("- \(AIChapterLink.markdown(chapterIndex: hit.chapterIndex))\(times): \(snippet(hit, options: options))")
        }
        if outcome.hits.count > maxListedChapters {
            lines.append("Còn \(outcome.hits.count - maxListedChapters) chương nữa có từ này.")
        }
        return lines.joined(separator: "\n")
    }

    /// Câu chứa từ khoá (dịch khi truyện đang bật dịch), in đậm từ khoá.
    private static func snippet(_ hit: AIBookTextSearch.ChapterHit, options: ChineseTextPipeline.Options) -> String {
        let shown = ChineseTextPipeline.content(hit.sentence, options)
        let term = ChineseTextPipeline.meta(hit.term, options).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let range = shown.range(of: term, options: .caseInsensitive) else { return escape(shown) }
        return escape(String(shown[..<range.lowerBound])) + "**" + escape(String(shown[range])) + "**"
            + escape(String(shown[range.upperBound...]))
    }

    // MARK: - /names

    private static func names(bookId: String) -> String {
        let book = AIBookDataInspector.shared.fetchBookDictionaryValues(bookId: bookId)
        guard !book.names.isEmpty || !book.vps.isEmpty else {
            return "Truyện này chưa có Name hay VietPhrase riêng nào."
        }
        var lines = ["Truyện này có **\(book.names.count) Name** và **\(book.vps.count) VietPhrase**."]
        let overlaps = AIBookDictionaryOverlap.find(
            names: book.names, vps: book.vps, global: TranslationManager.shared.dictionaryState.read()
        )
        guard !overlaps.isEmpty else {
            lines.append("Không có từ nào trùng mà khác nghĩa.")
            return lines.joined(separator: "\n")
        }
        lines.append("**\(overlaps.count) từ trùng nhưng khác nghĩa.** App đang dùng dòng trên cùng của mỗi từ.")
        for overlap in overlaps.prefix(maxListedOverlaps) {
            lines.append("### \(overlap.word)")
            lines += overlap.layers.map { "- \($0.title): \(escape($0.meaning))" }
        }
        if overlaps.count > maxListedOverlaps {
            lines.append("Còn \(overlaps.count - maxListedOverlaps) từ nữa.")
        }
        return lines.joined(separator: "\n")
    }

    /// Chữ của truyện / từ điển đưa vào Markdown: vô hiệu ký tự định dạng.
    private static func escape(_ text: String) -> String {
        var result = ""
        for character in text {
            if "\\*_`[]<>~".contains(character) { result.append("\\") }
            result.append(character)
        }
        return result
    }
}
