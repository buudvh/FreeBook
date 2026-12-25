import Foundation

/// Kiểm và chuẩn hoá tham số AI đưa cho công cụ theo `input` tiện ích đã khai.
struct AIExtensionToolArguments: Sendable {
    /// Trần mỗi ô chữ: đủ cho câu tìm, không đủ để tuồn cả chương ra ngoài.
    static let maxTextLength = 200
    private static let maxListItems = 20

    /// Đưa cho script; ô `result` đã là `{ title, url }`.
    let values: AIJSONValue
    /// Chữ hiện ở dòng bước: người đọc thấy đúng những gì AI đã gửi đi.
    let shown: String

    static func resolve(
        _ tool: AIExtensionTool, _ arguments: AIJSONValue, session: AISourceSession?
    ) throws -> AIExtensionToolArguments {
        var values: [String: AIJSONValue] = [:]
        var shown: [String] = []
        for input in tool.inputs {
            guard let raw = arguments[input.key], raw != .null, raw != .string("") else {
                guard !input.isRequired else { throw AISourceError("Thiếu \(input.key).") }
                continue
            }
            let (value, label) = try resolve(raw, input, session: session)
            values[input.key] = value
            shown.append(label)
        }
        return AIExtensionToolArguments(values: .object(values), shown: shown.joined(separator: ", "))
    }

    private static func resolve(
        _ raw: AIJSONValue, _ input: AIExtensionToolInput, session: AISourceSession?
    ) throws -> (AIJSONValue, String) {
        switch input.kind {
        case .string:
            let text = try Self.text(raw, input)
            return (.string(text), text)
        case .number:
            guard let number = raw.doubleValue, number.isFinite else { throw AISourceError("\(input.key) phải là số.") }
            let label = number == number.rounded() && abs(number) < 1e15 ? String(Int(number)) : String(number)
            return (.double(number), label)
        case .boolean:
            guard let flag = raw.boolValue else { throw AISourceError("\(input.key) phải là true hoặc false.") }
            return (.bool(flag), "\(input.description.isEmpty ? input.key : input.description): \(flag ? "có" : "không")")
        case .choice:
            let text = try Self.text(raw, input)
            guard input.values.contains(text) else {
                throw AISourceError("\(input.key) phải là một trong: \(input.values.joined(separator: ", ")).")
            }
            return (.string(text), text)
        case .list:
            let items = try (raw.arrayValue ?? [raw]).prefix(maxListItems).map { try text($0, input) }
            return (.array(items.map(AIJSONValue.string)), items.joined(separator: ", "))
        case .result:
            let link = try Self.link(try Self.text(raw, input), session: session)
            return (.object(["title": .string(link.title), "url": .string(link.url)]), link.title)
        }
    }

    private static func text(_ value: AIJSONValue, _ input: AIExtensionToolInput) throws -> String {
        let text: String
        switch value {
        case .string(let string): text = string.trimmingCharacters(in: .whitespacesAndNewlines)
        case .int(let number): text = String(number)
        case .double(let number): text = String(number)
        default: throw AISourceError("\(input.key) phải là chữ.")
        }
        // Link người đọc tự dán có thể dài.
        let limit = input.kind == .result ? 2_000 : maxTextLength
        guard text.count <= limit else { throw AISourceError("\(input.key) dài quá \(limit) chữ, viết ngắn lại.") }
        return text
    }

    /// Kết quả đã tìm được, hoặc link **người đọc** tự dán vào câu hỏi. AI không được tự nghĩ ra địa chỉ.
    private static func link(_ text: String, session: AISourceSession?) throws -> AIExtensionToolOutput.Link {
        if let link = session?.link(text) { return link }
        if let url = AIExtensionToolReplyMapper.webURL(text), session?.isPasted(url) ?? true {
            return AIExtensionToolOutput.Link(title: url, url: url, summary: "")
        }
        throw AISourceError("Không có kết quả mang id \(text.prefix(40)), tìm lại trước.")
    }
}
