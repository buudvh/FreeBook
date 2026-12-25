import Foundation

/// Đổi hội thoại dạng chung (`OpenAIChatRequest.Message`) sang thân yêu cầu của Anthropic Messages API.
extension AnthropicClient {
    /// Độ dài tối đa xin cho câu trả lời dạng luồng. Trước đây 4096 nên câu trả lời dài bị cắt ngang; model đời mới còn
    /// tính cả phần suy nghĩ vào đây. Model có trần thấp hơn thì tự gửi lại với trần của nó (`lowerOutputLimit`).
    static let streamingMaxTokens = 32_000

    /// Chuyển đổi và chuẩn hoá mảng `OpenAIChatRequest.Message`: gộp tin `system`, gộp tin liền nhau cùng vai (Anthropic bắt
    /// xen kẽ), kết quả công cụ thành khối `tool_result` trong **một** tin người dùng.
    func prepareAnthropicPayload(
        messages: [OpenAIChatRequest.Message],
        model: String,
        tools: [OpenAIChatRequest.Tool]? = nil,
        maxTokens: Int,
        temperature: Double?,
        stream: Bool
    ) -> AnthropicMessageRequest {
        var systemChunks: [String] = []
        var converted: [AnthropicMessageRequest.Message] = []

        func append(role: String, content: AnthropicMessageRequest.Content) {
            guard let last = converted.last, last.role == role else {
                converted.append(.init(role: role, content: content))
                return
            }
            let merged: AnthropicMessageRequest.Content
            if case .text(let old) = last.content, case .text(let new) = content {
                merged = .text(old + "\n\n" + new)
            } else {
                merged = .blocks(last.content.asBlocks + content.asBlocks)
            }
            converted[converted.count - 1] = .init(role: role, content: merged)
        }

        for message in messages {
            if let blocks = message.anthropicBlocks {
                append(role: "assistant", content: .blocks(blocks))
                continue
            }
            let text = message.content?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if message.role == "tool" {
                append(role: "user", content: .blocks([.object([
                    "type": .string("tool_result"),
                    "tool_use_id": .string(message.tool_call_id ?? ""),
                    "content": .string(text.isEmpty ? "(trống)" : text)
                ])]))
            } else if !text.isEmpty {
                if message.role == "system" {
                    systemChunks.append(text)
                } else {
                    append(role: message.role == "assistant" ? "assistant" : "user", content: .text(text))
                }
            }
        }

        // Tin đầu tiên phải là của người dùng.
        if let first = converted.first, first.role != "user" {
            converted.insert(.init(role: "user", content: .text("Tiếp tục.")), at: 0)
        }

        return AnthropicMessageRequest(
            model: model,
            system: systemChunks.isEmpty ? nil : systemChunks.joined(separator: "\n\n"),
            messages: converted,
            tools: tools?.map {
                .init(name: $0.function.name, description: $0.function.description, input_schema: $0.function.parameters)
            },
            max_tokens: maxTokens,
            temperature: temperature,
            stream: stream
        )
    }
}
