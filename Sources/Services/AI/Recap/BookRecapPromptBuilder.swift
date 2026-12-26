import Foundation

/// Dựng câu hỏi "Trước đó có gì?": 10 chương ngay trước chương đang đọc + trí nhớ AI đã lưu ở các chương trước đó. Không
/// đưa gì từ chương đang đọc trở đi, nên AI không có gì để lộ. Giới hạn này chỉ của phần tóm tắt; Trợ lý AI vẫn xem mọi
/// chương.
enum BookRecapPromptBuilder {
    static let chapterCount = 10

    struct Prompt: Sendable {
        let messages: [OpenAIChatRequest.Message]
        let chapterCount: Int
    }

    enum Failure: LocalizedError {
        case nothingToRead

        var errorDescription: String? {
            "Chưa có chương nào trước chỗ đang đọc được tải về máy, nên AI không có gì để tóm tắt."
        }
    }

    static func make(bookId: String, packageId: String, beforeChapter: Int, profile: AIProviderProfile) async throws -> Prompt {
        let options = ChineseTextPipeline.options(bookId: bookId, packageId: packageId)
        let chapters = await AIBookDataInspector.shared
            .fetchDownloadedChapters(bookId: bookId, fromChapterIndex: max(0, beforeChapter - chapterCount))
            .filter { $0.index < beforeChapter }
        let loaded = await AINameScanTextLoader.loadTexts(
            bookId: bookId, chapters: chapters, convertsTraditional: options.converts
        ) { _ in }
        guard let texts = loaded?.texts else { throw CancellationError() }
        let memory = memoryText(bookId: bookId, beforeChapter: beforeChapter)
        guard !texts.isEmpty || !memory.isEmpty else { throw Failure.nothingToRead }

        let share = characterBudget(profile) / max(texts.count, 1)
        let story = texts.map { "### Chương \($0.index + 1): \($0.title)\n\(shortened($0.text, to: share))" }
            .joined(separator: "\n\n")
        let content = instructions + names(bookId: bookId, in: story + memory) + memory
            + "\n\n[Nội dung các chương gần nhất]:\n" + story
        return Prompt(messages: [OpenAIChatRequest.Message(role: "user", content: content)], chapterCount: texts.count)
    }

    private static let instructions = """
    Người đọc bỏ truyện này một thời gian và sắp đọc tiếp. Dựa vào các chương và ghi nhớ bên dưới, giúp họ nhớ lại. Chỉ \
    dùng những gì có ở dưới, không đoán chuyện sau đó, không dùng hiểu biết riêng về truyện này.

    Trả lời bằng tiếng Việt, chỉ một đối tượng JSON, không thêm chữ nào khác:
    {"recent":[{"text":"…","chapter":12}],"people":[{"name":"…","text":"…","chapter":12}],"open":[{"text":"…","chapter":12}]}

    - recent: 3 đến 5 việc quan trọng vừa xảy ra, cũ trước mới sau, mỗi việc một câu.
    - people: 3 đến 6 người còn liên quan tới chỗ đang đọc; text là một câu nói họ là ai và đang thế nào.
    - open: 1 đến 4 điều chưa có lời giải.
    - chapter: số chương có chi tiết đó, đúng như số ghi ở đầu chương hoặc trong ghi nhớ.
    - Tên riêng viết theo bảng tên nếu có, không có thì theo âm Hán Việt.
    """

    /// Tổng số chữ của các chương. Provider web nhận câu hỏi ngắn hơn hẳn API (`ChatGPTWebPromptBudget`,
    /// `GoogleAIModePromptBudget`) và không cho cắt tin của người dùng, nên phải tự giữ trong mức đó.
    private static func characterBudget(_ profile: AIProviderProfile) -> Int {
        if profile.isGoogleAIMode { return 3_600 }
        if profile.isChatGPTWeb { return 14_000 }
        if profile.isGeminiWeb { return 24_000 }
        return 60_000
    }

    /// Chương dài hơn phần được chia: giữ đoạn đầu và đoạn cuối, chỗ hay có chuyện nhất.
    private static func shortened(_ text: String, to limit: Int) -> String {
        guard text.count > limit else { return text }
        return "\(text.prefix(limit * 2 / 5))\n[…]\n\(text.suffix(limit * 3 / 5))"
    }

    /// Chỉ mục biết chắc thuộc chương trước chỗ đang đọc; mục không ghi chương thì bỏ vì không biết có lộ chuyện sau không.
    private static func memoryText(bookId: String, beforeChapter: Int) -> String {
        let lines = BookAIMemoryStore.shared.loadMemory(for: bookId).entries
            .filter { entry in entry.chapterIndex.map { $0 < beforeChapter } ?? false }
            .suffix(40)
            .map { "- \($0.subject.isEmpty ? "" : "\($0.subject): ")\($0.text) (chương \(($0.chapterIndex ?? 0) + 1))" }
        return lines.isEmpty ? "" : "\n\n[Ghi nhớ từ các chương trước]:\n" + lines.joined(separator: "\n")
    }

    /// Tên riêng của truyện, chỉ những tên có trong phần đưa cho AI.
    private static func names(bookId: String, in text: String) -> String {
        let used = AIBookDataInspector.shared.fetchBookDictionaryValues(bookId: bookId).names
            .filter { text.contains($0.key) }
            .sorted { $0.key.count > $1.key.count }
            .prefix(60)
        return used.isEmpty ? "" : "\n\n[Bảng tên]:\n" + used.map { "\($0.key) = \($0.value)" }.joined(separator: "\n")
    }
}
