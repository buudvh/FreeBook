import Foundation

/// Công cụ tra trên máy: mục lục, chương, tìm, từ điển, dịch nhanh.
extension AIBookToolbox {
    private static let chapterPartLength = 12_000
    private static let maxListedHits = 40

    func listChapters(_ arguments: AIJSONValue) async -> Result {
        guard let toc = try? await ChapterStore.shared.fetchOrderedTOC(bookId: bookId), !toc.isEmpty else {
            return .failure("Chưa có mục lục trên máy.")
        }
        let count = min(max(arguments["count"]?.intValue ?? 30, 1), 100)
        let first = (arguments["from"]?.intValue).map { $0 - 1 } ?? max(0, scope.currentChapterIndex - count / 2)
        let visible = toc.filter { $0.index >= first && scope.allows($0.index) && !$0.isSection }.prefix(count)
        let rows = visible.map { chapter in
            let translated = chapter.titleTrans.map { $0.isEmpty ? "" : " (\($0))" } ?? ""
            return "\(chapter.index + 1). \(chapter.title)\(translated)\(chapter.isCached ? " [đã tải]" : "")"
        }
        let header = "Truyện có \(toc.count) chương. Tên các chương sau vị trí đọc bị ẩn."
        return Result(output: ([header] + rows).joined(separator: "\n"), detail: "\(toc.count) chương")
    }

    func readChapter(_ arguments: AIJSONValue, progress: @Sendable (String) -> Void) async -> Result {
        guard let number = arguments["chapter"]?.intValue, number > 0 else { return .failure("Thiếu số chương.") }
        guard scope.allows(number - 1) else { return .failure(blockedMessage(number)) }
        let stored = await AIBookDataInspector.shared.readRawChapterContent(
            bookId: bookId, chapterIndex: number - 1, convertsTraditional: convertsTraditional
        ) ?? ""
        if !stored.isEmpty {
            return Self.partResult(stored, part: arguments["part"]?.intValue, header: "Chương \(number)")
        }
        do {
            let content = try await autoDownload(chapterIndex: number - 1, progress: progress)
            var result = Self.partResult(content, part: arguments["part"]?.intValue, header: "Chương \(number)")
            result.detail = result.detail.isEmpty ? "vừa tải" : "vừa tải, \(result.detail)"
            return result
        } catch {
            return .failure("Chương \(number) chưa có trên máy và không tải được: \(error.localizedDescription)")
        }
    }

    /// Cắt chữ dài thành từng phần cho vừa một lần trả lời.
    static func partResult(_ content: String, part: Int?, header: String) -> Result {
        let parts = max(1, (content.count + chapterPartLength - 1) / chapterPartLength)
        let part = min(max(part ?? 1, 1), parts)
        let text = content.dropFirst((part - 1) * chapterPartLength).prefix(chapterPartLength)
        let suffix = parts > 1 ? "phần \(part)/\(parts)" : ""
        return Result(output: "\(header) \(suffix)\n\(text)", detail: suffix)
    }

    func searchBook(_ arguments: AIJSONValue) async -> Result {
        let query = (arguments["query"]?.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return .failure("Thiếu từ cần tìm.") }
        let forms = await AIBookTermResolver.chineseForms(of: query, bookId: bookId)
        let outcome = await AIBookTextSearch.search(
            bookId: bookId,
            terms: forms.contains(query) ? forms : forms + [query],
            allows: scope.allows,
            convertsTraditional: convertsTraditional
        )
        guard outcome.scannedChapters > 0 else { return .failure("Chưa tải chương nào trong phần được xem.") }
        let written = outcome.chapterCounts.sorted { $0.value > $1.value }.map(\.key)
        let equals = TranslateUtils.containsChinese(query) || written.isEmpty ? "" : "\(written.joined(separator: ", ")): "
        guard !outcome.hits.isEmpty else {
            let tried = forms.isEmpty ? "Không đổi được sang chữ Hán." : "Đã thử: \(forms.prefix(6).joined(separator: ", "))."
            return Result(output: "Không thấy trong \(outcome.scannedChapters) chương đã tải. \(tried)", detail: "không thấy")
        }
        var lines = ["\(equals)có trong \(outcome.hits.count)/\(outcome.scannedChapters) chương đã tải được xem"]
        lines += outcome.hits.prefix(Self.maxListedHits).map {
            "Chương \($0.chapterIndex + 1) (\($0.count) lần): \($0.sentence)"
        }
        if outcome.hits.count > Self.maxListedHits, let last = outcome.hits.last {
            lines.append("… và \(outcome.hits.count - Self.maxListedHits) chương nữa, chương cuối cùng có nó: \(last.chapterIndex + 1)")
        }
        return Result(output: lines.joined(separator: "\n"), detail: "\(equals)\(outcome.hits.count) chương đã tải có từ này")
    }

    func lookupDictionary(_ arguments: AIJSONValue) -> Result {
        let words = (arguments["words"]?.arrayValue ?? []).compactMap(\.stringValue).filter { !$0.isEmpty }.prefix(30)
        guard !words.isEmpty else { return .failure("Thiếu từ cần tra.") }
        let lookup = AIBookDataInspector.shared.nameLookupContext(bookId: bookId)
        let options = ChineseTextPipeline.Options(converts: false, translates: true, dictionaryBookId: bookId)
        let rows = words.map { word in
            if let meaning = lookup.nameMeaning(word) { return "\(word): Name = \(meaning)" }
            if let meaning = lookup.vietPhraseMeaning(word) { return "\(word): VietPhrase = \(meaning)" }
            return "\(word): không có mục riêng, app đang ghép thành \"\(ChineseTextPipeline.meta(word, options))\""
        }
        return Result(output: rows.joined(separator: "\n"), detail: words.joined(separator: ", "))
    }

    func quickTranslate(_ arguments: AIJSONValue) -> Result {
        let text = String((arguments["text"]?.stringValue ?? "").prefix(2000))
        guard !text.isEmpty else { return .failure("Thiếu đoạn cần dịch.") }
        let options = ChineseTextPipeline.Options(
            converts: convertsTraditional, translates: true, dictionaryBookId: bookId
        )
        return Result(output: text.components(separatedBy: .newlines)
            .map { ChineseTextPipeline.content($0, options) }
            .joined(separator: "\n"))
    }

    func blockedMessage(_ number: Int) -> String {
        "Chương \(number) nằm sau chỗ đang đọc (chương \(scope.currentChapterIndex + 1)) nên bị chặn."
    }
}
