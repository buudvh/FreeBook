import Foundation

/// Gom các gói SSE của `/chat/completions` (OpenAI và mọi API tương thích) thành chữ, lời gọi công cụ và lý do dừng.
struct OpenAIStreamAccumulator {
    private struct Call {
        var id: String
        var name: String
        var arguments: String
        var extraContent: AIJSONValue?
    }

    private var text = ""
    private var reasoning = ""
    private var calls: [Call] = []
    /// Vị trí trong `calls` theo `index` provider gửi.
    private var positions: [Int: Int] = [:]
    private(set) var finishReason: String?

    /// Đọc một gói (phần sau `data:`), trả về chữ mới (nếu có). Ném lỗi khi gói là lỗi provider gửi giữa luồng.
    mutating func consume(_ payload: String) throws -> String? {
        guard let json = AIJSONValue.parse(payload) else { return nil }
        if let error = json["error"], error != .null {
            let message = error["message"]?.stringValue ?? error.stringValue ?? payload
            throw NSError(domain: "OpenAIClient", code: error["code"]?.intValue ?? -1, userInfo: [NSLocalizedDescriptionKey: "Lỗi API giữa câu trả lời: \(message)"])
        }
        guard let choice = json["choices"]?.arrayValue?.first else { return nil }
        if let reason = choice["finish_reason"]?.stringValue, !reason.isEmpty { finishReason = reason }
        guard let delta = choice["delta"] else { return nil }
        if let chunk = delta["reasoning_content"]?.stringValue { reasoning += chunk }
        for (offset, item) in (delta["tool_calls"]?.arrayValue ?? []).enumerated() {
            appendCall(item, fallbackIndex: offset)
        }
        guard let chunk = delta["content"]?.stringValue, !chunk.isEmpty else { return nil }
        text += chunk
        return chunk
    }

    private mutating func appendCall(_ item: AIJSONValue, fallbackIndex: Int) {
        let index = item["index"]?.intValue ?? fallbackIndex
        let id = item["id"]?.stringValue ?? ""
        let name = item["function"]?["name"]?.stringValue ?? ""
        let arguments = item["function"]?["arguments"]?.stringValue ?? ""
        // Có provider gửi mọi lời gọi song song cùng `index` 0 nhưng `id` khác nhau ⇒ `id` mới là lời gọi mới.
        if let position = positions[index], id.isEmpty || calls[position].id.isEmpty || calls[position].id == id {
            if calls[position].id.isEmpty { calls[position].id = id }
            if calls[position].name.isEmpty { calls[position].name = name }
            calls[position].arguments += arguments
            if let extra = item["extra_content"] { calls[position].extraContent = extra }
        } else {
            positions[index] = calls.count
            calls.append(Call(id: id, name: name, arguments: arguments, extraContent: item["extra_content"]))
        }
    }

    /// Tin trợ lý kèm lời gọi công cụ để gửi lại lượt sau; `nil` khi không có lời gọi nào dùng được. Bị cắt vì độ dài
    /// thì tham số công cụ có thể dở dang ⇒ không chạy.
    func toolTurn() -> OpenAIChatRequest.Message? {
        guard stopReason != .truncated else { return nil }
        let usable = calls.filter { !$0.name.isEmpty }
        guard !usable.isEmpty else { return nil }
        return OpenAIChatRequest.Message(
            role: "assistant",
            content: text.isEmpty ? nil : text,
            tool_calls: usable.enumerated().map { offset, call in
                OpenAIChatRequest.ToolCall(
                    id: call.id.isEmpty ? "call_\(offset)" : call.id,
                    function: .init(name: call.name, arguments: call.arguments.isEmpty ? "{}" : call.arguments),
                    extra_content: call.extraContent
                )
            },
            reasoning_content: reasoning.isEmpty ? nil : reasoning
        )
    }

    var stopReason: AIChatStreamEvent.StopReason {
        if finishReason == "length" || finishReason == "max_tokens" { return .truncated }
        return calls.isEmpty ? .completed : .toolCalls
    }
}
