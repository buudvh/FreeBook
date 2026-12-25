import Foundation

/// Công cụ đề xuất sửa dữ liệu. App tự kiểm và tự ghi bằng chứng (đã có trong từ điển chưa, thấy ở chương nào) thay vì tin
/// lời AI. Manual / Plan ⇒ thẻ chờ duyệt; Bypass ⇒ ghi ngay, trừ khi câu trả lời đã dùng công cụ của tiện ích.
extension AIBookToolbox {
    func proposeEntry(_ arguments: AIJSONValue, isName: Bool) async -> Result {
        let word = (arguments["chinese"]?.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let meaning = DictionaryTextFileStore.normalizeMeaning(arguments["vietnamese"]?.stringValue ?? "")
        guard !word.isEmpty, !meaning.isEmpty else { return .failure("Thiếu chữ Hán hoặc nghĩa.") }
        guard TranslateUtils.containsChinese(word) else { return .failure("\"\(word)\" không phải chữ Hán.") }

        let kind = isName ? "Name" : "VietPhrase"
        let lookup = AIBookDataInspector.shared.nameLookupContext(bookId: bookId)
        let existing = isName ? lookup.nameMeaning(word) : lookup.vietPhraseMeaning(word)
        if let existing, existing.caseInsensitiveCompare(meaning) == .orderedSame, existing == meaning {
            return Result(output: "\(word) = \(meaning) đã có sẵn trong \(kind), không cần thêm.", detail: "đã có sẵn")
        }
        let outcome = await AIBookTextSearch.search(
            bookId: bookId, terms: [word], allows: scope.allows, convertsTraditional: convertsTraditional
        )
        guard !outcome.hits.isEmpty else {
            return .failure("Không thấy \(word) trong chương đã tải nào được xem, kiểm lại chữ Hán.")
        }
        let chapters = outcome.hits.prefix(3).map { "\($0.chapterIndex + 1)" }.joined(separator: ", ")
        let more = outcome.hits.count > 3 ? " và \(outcome.hits.count - 3) chương nữa" : ""
        let state = existing.map { $0.isEmpty ? "Đang có nghĩa khác" : "Đang dịch là \($0)" } ?? "Chưa có trong từ điển"
        return await submit(AIHarnessAction(
            type: isName ? .addCustomName : .addVietPhraseEntry,
            title: "\(word) → \(meaning)",
            detail: "\(kind) của truyện này. \(state). Thấy ở chương \(chapters)\(more).",
            payload: ["original": word, "meaning": meaning]
        ))
    }

    func proposeBookmark(_ arguments: AIJSONValue) async -> Result {
        guard let number = arguments["chapter"]?.intValue, number > 0 else { return .failure("Thiếu số chương.") }
        guard scope.allows(number - 1) else { return .failure(blockedMessage(number)) }
        guard let toc = try? await ChapterStore.shared.fetchOrderedTOC(bookId: bookId),
              let chapter = toc.first(where: { $0.index == number - 1 }) else {
            return .failure("Không có chương \(number) trong mục lục.")
        }
        if BookAnnotationStore.load(bookId: bookId).bookmark(chapterIndex: chapter.index) != nil {
            return Result(output: "Chương \(number) đã có dấu trang.", detail: "đã có sẵn")
        }
        let title = chapter.titleTrans.flatMap { $0.isEmpty ? nil : $0 } ?? chapter.title
        return await submit(AIHarnessAction(
            type: .addBookmark,
            title: "Dấu trang chương \(number)",
            detail: [title, arguments["reason"]?.stringValue ?? ""].filter { !$0.isEmpty }.joined(separator: ". "),
            payload: ["chapterIndex": "\(chapter.index)", "chapterTitle": title, "chapterUrl": chapter.url]
        ))
    }

    /// Không ghi thẳng được (`writesDirectly`): đưa thẻ chờ duyệt. Bypass: chạy luôn rồi báo kết quả thật.
    func submit(_ action: AIHarnessAction) async -> Result {
        guard writesDirectly else {
            var action = action
            action.payload[AIHarnessAction.approvalNoteKey] = approvalNote
            return Result(output: "Đã hiện thẻ chờ người đọc duyệt: \(action.title). Chưa lưu.", detail: "chờ duyệt", action: action)
        }
        let done = await AIHarnessService.shared.perform(action, bookId: bookId)
        let isSaved = done.status == .executed
        return Result(
            output: isSaved ? "Đã lưu: \(action.title)." : "Lưu thất bại: \(done.detail)",
            detail: isSaved ? "đã lưu" : "lưu thất bại",
            action: done,
            isFailure: !isSaved
        )
    }

    /// Vì sao thẻ vẫn chờ duyệt dù đang ở Bypass; `nil` ở các chế độ khác.
    var approvalNote: String? {
        guard mode == .bypass, sources.hasUsedExtensionTool else { return nil }
        let origin = sources.hasUsedNetworkTool ? "dữ liệu từ web" : "công cụ của tiện ích"
        return "Câu trả lời có dùng \(origin) nên vẫn cần duyệt, dù đang ở Bypass."
    }
}
