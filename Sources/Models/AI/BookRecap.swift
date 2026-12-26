import Foundation

/// Kết quả "Trước đó có gì?" đã đọc từ câu trả lời của AI.
struct BookRecap: Equatable, Sendable {
    struct Item: Identifiable, Equatable, Sendable {
        let id = UUID()
        /// Chỉ mục "Người cần nhớ" có tên.
        let name: String
        let text: String
        /// Chỉ số từ 0; `nil` khi AI không nói hoặc nói chương nằm ngoài phần đã đưa cho nó.
        let chapterIndex: Int?
    }

    let recent: [Item]
    let people: [Item]
    let unresolved: [Item]
    /// Câu trả lời không đúng khuôn JSON ⇒ hiện nguyên chữ thay vì bỏ một lượt gọi AI.
    let plainText: String
    /// Số chương AI đã đọc cho lần này.
    let chapterCount: Int

    /// `beforeChapter`: chương đang đọc (từ 0); link chỉ được trỏ tới chương trước nó.
    init(reply: String, beforeChapter: Int, chapterCount: Int) {
        self.chapterCount = chapterCount
        let json = Self.jsonObject(in: reply)
        func items(_ key: String) -> [Item] {
            (json?[key]?.arrayValue ?? []).compactMap { value in
                guard case .string(let text)? = value["text"], !text.isEmpty else { return nil }
                var name = ""
                if case .string(let given)? = value["name"] { name = given }
                return Item(name: name, text: text, chapterIndex: Self.chapterIndex(value["chapter"], before: beforeChapter))
            }
        }
        recent = items("recent")
        people = items("people")
        unresolved = items("open")
        plainText = recent.isEmpty && people.isEmpty && unresolved.isEmpty
            ? reply.trimmingCharacters(in: .whitespacesAndNewlines) : ""
    }

    private static func chapterIndex(_ value: AIJSONValue?, before limit: Int) -> Int? {
        let number: Int?
        switch value {
        case .int(let int)?: number = int
        case .double(let double)?: number = Int(exactly: double)
        case .string(let string)?: number = Int(string.filter { $0.isASCII && $0.isNumber })
        default: number = nil
        }
        guard let number, (1...max(limit, 1)).contains(number), limit > 0 else { return nil }
        return number - 1
    }

    /// Model hay bọc JSON trong ```json … ``` hoặc thêm lời dẫn: lấy từ dấu `{` đầu tới dấu `}` cuối.
    private static func jsonObject(in reply: String) -> AIJSONValue? {
        guard let start = reply.firstIndex(of: "{"), let end = reply.lastIndex(of: "}"), start < end else { return nil }
        return AIJSONValue.parse(String(reply[start...end]))
    }
}
