import Foundation

/// Gom các sự kiện SSE của Anthropic `/v1/messages` thành chữ, các khối nội dung nguyên vẹn (cả khối suy nghĩ có chữ ký —
/// lượt có công cụ phải gửi lại y nguyên) và lý do dừng.
struct AnthropicStreamAccumulator {
    private struct Block {
        var fields: [String: AIJSONValue]
        var text = ""
        var thinking = ""
        var signature = ""
        var partialJSON = ""
    }

    private var blocks: [Int: Block] = [:]
    private(set) var stopReasonText: String?

    /// Đọc một sự kiện (phần sau `data:`), trả về chữ mới (nếu có). Ném lỗi khi gặp sự kiện `error` giữa luồng.
    mutating func consume(_ payload: String) throws -> String? {
        guard let json = AIJSONValue.parse(payload) else { return nil }
        let index = json["index"]?.intValue ?? 0
        switch json["type"]?.stringValue {
        case "error":
            let message = json["error"]?["message"]?.stringValue ?? payload
            throw NSError(domain: "AnthropicClient", code: -1, userInfo: [NSLocalizedDescriptionKey: "Lỗi Anthropic giữa câu trả lời: \(message)"])
        case "content_block_start":
            guard case .object(let fields)? = json["content_block"] else { return nil }
            var block = Block(fields: fields)
            block.text = fields["text"]?.stringValue ?? ""
            block.thinking = fields["thinking"]?.stringValue ?? ""
            block.signature = fields["signature"]?.stringValue ?? ""
            blocks[index] = block
            return block.text.isEmpty ? nil : block.text
        case "content_block_delta":
            guard let delta = json["delta"] else { return nil }
            var block = blocks[index] ?? Block(fields: ["type": .string("text")])
            defer { blocks[index] = block }
            if let chunk = delta["thinking"]?.stringValue { block.thinking += chunk }
            if let chunk = delta["signature"]?.stringValue { block.signature += chunk }
            if let chunk = delta["partial_json"]?.stringValue { block.partialJSON += chunk }
            guard let chunk = delta["text"]?.stringValue, !chunk.isEmpty else { return nil }
            block.text += chunk
            return chunk
        case "message_delta":
            if let reason = json["delta"]?["stop_reason"]?.stringValue { stopReasonText = reason }
            return nil
        default:
            return nil
        }
    }

    /// Tin trợ lý kèm lời gọi công cụ để gửi lại lượt sau. Chỉ có khi Claude dừng **đúng** vì muốn gọi công cụ: chạm giới
    /// hạn độ dài hay dừng vì lý do khác thì tham số có thể dở dang.
    func toolTurn() -> OpenAIChatRequest.Message? {
        guard stopReasonText == "tool_use" else { return nil }
        var content: [AIJSONValue] = []
        var calls: [OpenAIChatRequest.ToolCall] = []
        var text = ""
        for index in blocks.keys.sorted() {
            guard let block = blocks[index] else { continue }
            var fields = block.fields
            switch fields["type"]?.stringValue {
            case "text":
                // Khối chữ rỗng bị API từ chối khi gửi lại.
                guard !block.text.isEmpty else { continue }
                fields["text"] = .string(block.text)
                text += block.text
            case "thinking":
                fields["thinking"] = .string(block.thinking)
                fields["signature"] = .string(block.signature)
            case "tool_use":
                let arguments = block.partialJSON.isEmpty ? "{}" : block.partialJSON
                var input = AIJSONValue.parse(arguments) ?? .object([:])
                if case .object = input {} else { input = .object([:]) }
                fields["input"] = input
                calls.append(.init(
                    id: fields["id"]?.stringValue,
                    function: .init(name: fields["name"]?.stringValue ?? "", arguments: arguments)
                ))
            default:
                break
            }
            content.append(.object(fields))
        }
        guard !calls.isEmpty else { return nil }
        return OpenAIChatRequest.Message(
            role: "assistant", content: text.isEmpty ? nil : text, tool_calls: calls, anthropicBlocks: content
        )
    }

    var stopReason: AIChatStreamEvent.StopReason {
        switch stopReasonText {
        case "max_tokens", "model_context_window_exceeded": return .truncated
        case "tool_use": return .toolCalls
        default: return .completed
        }
    }

    /// Bộ lọc an toàn từ chối trả lời (HTTP 200, `stop_reason: "refusal"`).
    var isRefusal: Bool { stopReasonText == "refusal" }
}
