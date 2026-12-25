import Foundation

/// Trả lời dạng luồng của Anthropic Messages API.
extension AnthropicClient {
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
        guard let url = resolveEndpoint(baseURL: config.baseURL, path: "messages") else { throw URLError(.badURL) }
        let keys = config.activeProfile.allEffectiveApiKeys()
        let candidateKeys = keys.isEmpty ? [config.apiKey] : keys

        for (index, key) in candidateKeys.enumerated() {
            var hasEmittedText = false
            do {
                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
                request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
                request.timeoutInterval = 120
                applyAuthHeaders(to: &request, apiKey: key, authHeader: config.activeProfile.anthropicAuthHeader)

                let payload = prepareAnthropicPayload(
                    messages: messages,
                    model: config.selectedModel,
                    tools: tools,
                    maxTokens: outputLimits[config.selectedModel] ?? Self.streamingMaxTokens,
                    temperature: temperatureToSend(for: config),
                    stream: true
                )
                request.httpBody = try JSONEncoder().encode(payload)

                let bytes: URLSession.AsyncBytes
                switch try await openMessagesStream(request: request, payload: payload) {
                case .opened(let opened):
                    bytes = opened
                case .failed(let status, let body):
                    let detail = body.isEmpty ? "HTTP \(status)" : "HTTP \(status): \(body)"
                    throw NSError(domain: "AnthropicClient", code: status, userInfo: [NSLocalizedDescriptionKey: "Lỗi Anthropic API (\(detail))"])
                }

                var accumulator = AnthropicStreamAccumulator()
                for try await line in bytes.lines {
                    guard line.hasPrefix("data:") else { continue }
                    let data = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                    if let text = try accumulator.consume(data) {
                        hasEmittedText = true
                        continuation.yield(.text(text))
                    }
                }
                // Luồng đóng êm mà không có lý do dừng ⇒ bị cắt giữa chừng, không phải trả lời xong.
                guard accumulator.stopReasonText != nil else { throw URLError(.networkConnectionLost) }
                if accumulator.isRefusal {
                    throw NSError(domain: "AnthropicClient", code: -1, userInfo: [NSLocalizedDescriptionKey: "Claude từ chối trả lời nội dung này."])
                }
                if let turn = accumulator.toolTurn() { continuation.yield(.toolTurn(turn)) }
                continuation.yield(.finished(accumulator.stopReason))
                return
            } catch {
                guard !Task.isCancelled, !hasEmittedText, index < candidateKeys.count - 1,
                      Self.isWorthNextKey(error) else { throw error }
                AppLogger.shared.log("⚠️ Anthropic Streaming Key [\(index + 1)/\(candidateKeys.count)] thất bại: \(error.localizedDescription). Thử key tiếp...")
            }
        }
    }

    /// Lỗi đáng thử key khác: key sai / hết hạn mức, hoặc lỗi mạng. Lỗi HTTP khác (400, 404…) key nào cũng vậy.
    static func isWorthNextKey(_ error: Error) -> Bool {
        let nsError = error as NSError
        guard nsError.domain == "AnthropicClient" else { return true }
        return [401, 403, 429].contains(nsError.code)
    }
}
