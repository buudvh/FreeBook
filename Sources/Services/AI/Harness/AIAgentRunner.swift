import Foundation

/// Vòng hỏi – tra – trả lời của Trợ lý AI với provider dùng API key: gửi câu hỏi kèm công cụ, chạy các công cụ AI gọi, trả
/// kết quả rồi gửi tiếp, tới khi AI trả lời xong. Khung chat chỉ thấy `AIAgentEvent`.
///
/// Trong một lượt, hội thoại chỉ **nối thêm** (tin trợ lý kèm lời gọi công cụ gửi lại nguyên vẹn): Claude gắn khối suy nghĩ
/// với đúng hội thoại sinh ra nó, sửa tin cũ là bị từ chối.
actor AIAgentRunner {
    static let shared = AIAgentRunner()

    /// Số vòng được tra cứu; quá thì mọi lời gọi nhận "hết lượt" để AI trả lời bằng những gì đã có.
    private static let maxLookupRounds = 8

    /// Model đã từ chối công cụ trong phiên app (`providerId|model`) ⇒ các lượt sau chat thường luôn, khỏi mất một lượt lỗi.
    private var modelsWithoutTools: Set<String> = []

    nonisolated func stream(
        config: AIConfiguration,
        messages: [OpenAIChatRequest.Message],
        toolbox: AIBookToolbox?
    ) -> AsyncThrowingStream<AIAgentEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.run(config: config, messages: messages, toolbox: toolbox) { continuation.yield($0) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Model đã từ chối công cụ trong phiên app này (màn Công cụ AI hiện cho người đọc biết).
    func rejectsTools(_ config: AIConfiguration) -> Bool {
        modelsWithoutTools.contains("\(config.activeProfileId)|\(config.selectedModel)")
    }

    private func run(
        config: AIConfiguration,
        messages: [OpenAIChatRequest.Message],
        toolbox: AIBookToolbox?,
        emit: @Sendable (AIAgentEvent) -> Void
    ) async throws {
        let modelKey = "\(config.activeProfileId)|\(config.selectedModel)"
        guard let toolbox, !modelsWithoutTools.contains(modelKey) else {
            _ = try await ask(config: config, messages: messages, tools: nil, separator: "", emit: emit)
            return
        }

        var conversation = Self.adding(toolbox.instructions, to: messages)
        var hasText = false
        for round in 0...(Self.maxLookupRounds + 1) {
            let reply: Reply
            do {
                reply = try await ask(
                    config: config, messages: conversation, tools: toolbox.definitions,
                    separator: hasText ? "\n\n" : "", emit: emit
                )
            } catch where round == 0 && Self.isToolRejection(error) {
                modelsWithoutTools.insert(modelKey)
                AppLogger.shared.log("⚠️ 🤖 [AI] Model \(config.selectedModel) không nhận công cụ, chat thường: \(error.localizedDescription.prefix(200))")
                _ = try await ask(config: config, messages: messages, tools: nil, separator: "", emit: emit)
                return
            }
            hasText = hasText || reply.hasText
            guard let turn = reply.toolTurn else { return }
            guard round <= Self.maxLookupRounds else {
                emit(.finished(truncated: false))
                return
            }
            conversation.append(turn)
            for call in turn.tool_calls ?? [] {
                try Task.checkCancellation()
                let output = round < Self.maxLookupRounds
                    ? await run(call, in: toolbox, emit: emit)
                    : "Đã hết lượt tra cứu. Trả lời ngay bằng những gì đang có, nói rõ phần chưa tra được."
                conversation.append(OpenAIChatRequest.Message(role: "tool", content: output, tool_call_id: call.id))
            }
        }
    }

    private func run(
        _ call: OpenAIChatRequest.ToolCall, in toolbox: AIBookToolbox, emit: @Sendable (AIAgentEvent) -> Void
    ) async -> String {
        let name = call.function.name
        guard let arguments = AIJSONValue.parse(call.function.arguments), case .object = arguments else {
            return "Tham số không phải JSON hợp lệ, gọi lại."
        }
        var step = AIToolStep(title: toolbox.stepTitle(name, arguments))
        emit(.step(step))
        let started = step
        let result = await toolbox.run(name, arguments) { detail in
            var running = started
            running.detail = detail
            emit(.step(running))
        }
        step.detail = result.detail
        step.status = result.isFailure ? .failed : .done
        step.items = result.items.isEmpty ? nil : result.items
        step.toolOutput = result.toolOutput
        emit(.step(step))
        for action in [result.action].compactMap({ $0 }) + result.moreActions { emit(.action(action)) }
        AppLogger.shared.log("🤖 [AI] Công cụ \(name): \(result.isFailure ? "không được" : "xong"), \(result.output.count) ký tự")
        return result.output
    }

    private struct Reply {
        var hasText = false
        var toolTurn: OpenAIChatRequest.Message?
    }

    /// Một lần gọi API. Vòng còn lời gọi công cụ thì chưa phát `finished`.
    private func ask(
        config: AIConfiguration,
        messages: [OpenAIChatRequest.Message],
        tools: [OpenAIChatRequest.Tool]?,
        separator: String,
        emit: @Sendable (AIAgentEvent) -> Void
    ) async throws -> Reply {
        let stream = config.activeProfile.apiFormat == "anthropic"
            ? await AnthropicClient.shared.sendChatStreaming(config: config, messages: messages, tools: tools)
            : await OpenAIClient.shared.sendChatStreaming(config: config, messages: messages, tools: tools)
        var reply = Reply()
        for try await event in stream {
            switch event {
            case .text(let text):
                if !reply.hasText, !separator.isEmpty { emit(.text(separator)) }
                reply.hasText = true
                emit(.text(text))
            case .toolTurn(let turn):
                reply.toolTurn = turn
            case .finished(let reason):
                if reply.toolTurn == nil { emit(.finished(truncated: reason == .truncated)) }
            }
        }
        try Task.checkCancellation()
        return reply
    }

    private static func adding(_ instructions: String, to messages: [OpenAIChatRequest.Message]) -> [OpenAIChatRequest.Message] {
        guard let first = messages.first, first.role == "system" else {
            return [OpenAIChatRequest.Message(role: "system", content: instructions)] + messages
        }
        return [OpenAIChatRequest.Message(role: "system", content: (first.content ?? "") + instructions)] + messages.dropFirst()
    }

    /// API báo model / endpoint không hỗ trợ công cụ (mỗi nơi một câu, nhưng đều nhắc "tool" hoặc "function").
    private static func isToolRejection(_ error: Error) -> Bool {
        let nsError = error as NSError
        guard ["OpenAIClient", "AnthropicClient"].contains(nsError.domain), [400, 404, 422, 501].contains(nsError.code) else {
            return false
        }
        let message = nsError.localizedDescription.lowercased()
        return message.contains("tool") || message.contains("function")
    }
}
