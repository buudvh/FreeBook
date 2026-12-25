import Foundation

/// Trả lời dạng luồng của các API tương thích OpenAI (`/chat/completions`).
extension OpenAIClient {
    /// Gửi hội thoại và phát dần chữ, lời gọi công cụ (khi có `tools`) rồi lý do dừng.
    ///
    /// Chỉ đổi sang key kế tiếp khi **chưa phát chữ nào**: đang viết dở mà đứt mạng rồi gửi lại bằng key khác thì câu trả lời
    /// viết lại từ đầu, chữ bị lặp.
    public func sendChatStreaming(
        config: AIConfiguration,
        messages: [OpenAIChatRequest.Message],
        tools: [OpenAIChatRequest.Tool]? = nil
    ) -> AsyncThrowingStream<AIChatStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.stream(config: config, messages: messages, tools: tools, into: continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func stream(
        config: AIConfiguration,
        messages: [OpenAIChatRequest.Message],
        tools: [OpenAIChatRequest.Tool]?,
        into continuation: AsyncThrowingStream<AIChatStreamEvent, Error>.Continuation
    ) async throws {
        var endpoint = config.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !endpoint.hasSuffix("/chat/completions") {
            endpoint += endpoint.hasSuffix("/") ? "chat/completions" : "/chat/completions"
        }
        guard let url = URL(string: endpoint) else { throw URLError(.badURL) }
        let keys = config.activeProfile.allEffectiveApiKeys()
        let candidateKeys = keys.isEmpty ? [config.apiKey] : keys
        let body = try JSONEncoder().encode(OpenAIChatRequest(
            model: config.selectedModel,
            messages: messages,
            temperature: config.temperature,
            stream: true,
            tools: tools
        ))

        for (index, key) in candidateKeys.enumerated() {
            var hasEmittedText = false
            do {
                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
                request.timeoutInterval = 120
                request.httpBody = body
                let token = cleanToken(key)
                if !token.isEmpty {
                    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                }

                let (bytes, response) = try await session.bytes(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? -1
                guard (200...299).contains(status) else {
                    var errorBody = ""
                    for try await line in bytes.lines {
                        errorBody += line
                        if errorBody.count > 1000 { break }
                    }
                    throw NSError(domain: "OpenAIClient", code: status, userInfo: [NSLocalizedDescriptionKey: "Lỗi API HTTP \(status) (\(errorBody))"])
                }

                var accumulator = OpenAIStreamAccumulator()
                var isDone = false
                for try await line in bytes.lines {
                    guard line.hasPrefix("data:") else { continue }
                    let data = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                    if data == "[DONE]" {
                        isDone = true
                        break
                    }
                    if let text = try accumulator.consume(data) {
                        hasEmittedText = true
                        continuation.yield(.text(text))
                    }
                }
                // Luồng đóng êm mà không có dấu kết thúc nào ⇒ bị cắt giữa chừng, không phải trả lời xong.
                guard isDone || accumulator.finishReason != nil else { throw URLError(.networkConnectionLost) }
                if let turn = accumulator.toolTurn() { continuation.yield(.toolTurn(turn)) }
                continuation.yield(.finished(accumulator.stopReason))
                return
            } catch {
                guard !Task.isCancelled, !hasEmittedText, index < candidateKeys.count - 1,
                      Self.isWorthNextKey(error) else { throw error }
                AppLogger.shared.log("⚠️ OpenAI Streaming Key [\(index + 1)/\(candidateKeys.count)] thất bại: \(error.localizedDescription). Thử key tiếp...")
            }
        }
    }

    /// Lỗi đáng thử key khác: key sai / hết hạn mức, hoặc lỗi mạng. Lỗi HTTP khác (400, 404…) key nào cũng vậy.
    static func isWorthNextKey(_ error: Error) -> Bool {
        let nsError = error as NSError
        guard nsError.domain == "OpenAIClient" else { return true }
        return [401, 403, 429].contains(nsError.code)
    }
}
