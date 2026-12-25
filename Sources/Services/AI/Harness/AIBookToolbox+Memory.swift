import Foundation

/// Công cụ `remember`: ghi trí nhớ về truyện, **chỉ** khi câu trích có thật trong chương đã đọc.
extension AIBookToolbox {
    private static let quoteLength = 4...120

    func remember(_ arguments: AIJSONValue) async -> Result {
        let subject = Self.trimmed(arguments["subject"])
        let text = Self.trimmed(arguments["text"])
        let quote = Self.trimmed(arguments["quote"])
        guard let number = arguments["chapter"]?.intValue, number > 0, !subject.isEmpty, !text.isEmpty else {
            return .failure("Thiếu chủ đề, nội dung hoặc số chương.")
        }
        // Chặt hơn đọc chương: kể cả chương người đọc nhắc thẳng cũng không ghi, vì trí nhớ theo mọi lượt hỏi về sau.
        guard number - 1 <= scope.currentChapterIndex else { return .failure(blockedMessage(number)) }
        guard Self.quoteLength.contains(quote.count) else { return .failure("Câu trích phải dài 4 đến 120 chữ.") }
        guard let content = await AIBookDataInspector.shared.readRawChapterContent(
            bookId: bookId, chapterIndex: number - 1, convertsTraditional: convertsTraditional
        ) else {
            return .failure("Chương \(number) chưa tải về máy nên không kiểm được câu trích.")
        }
        guard Self.compact(content).contains(Self.compact(quote)) else {
            return .failure("Câu trích không có nguyên văn trong chương \(number), chép lại cho đúng.")
        }

        let entry = BookAIMemoryEntry(
            kind: arguments["kind"]?.stringValue.flatMap(BookAIMemoryEntry.Kind.init(rawValue:)) ?? .note,
            subject: subject, text: text, quote: quote, chapterIndex: number - 1
        )
        guard !BookAIMemoryStore.shared.loadMemory(for: bookId).entries.contains(where: { $0.isSameFact(as: entry) }) else {
            return Result(output: "Đã có trong trí nhớ.", detail: "đã có sẵn")
        }
        return await submit(AIHarnessAction(
            type: .saveMemory,
            title: "Ghi nhớ: \(subject)",
            detail: "\(entry.kind.title). \(text) “\(quote)” (chương \(number))",
            payload: entry.payload
        ))
    }

    private static func trimmed(_ value: AIJSONValue?) -> String {
        (value?.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Bỏ khoảng trắng / xuống dòng: AI hay chép câu trích liền một dòng.
    private static func compact(_ text: String) -> String {
        String(text.filter { !$0.isWhitespace })
    }
}
