import Foundation

/// Chuyển tài khoản Google giữa lượt chat của Reader (1.3.614) — tách khỏi `AIRuntimeCoordinator.swift` (file chính đã
/// dài) theo mẫu `X+Feature.swift`.
///
/// Chat Chế độ AI gắn với **một** cuộc chat bên Google (`mstk`), mà `mstk` thuộc tài khoản ⇒ tráo tài khoản giữa phiên thì
/// phải quên `mstk` của phiên đó để lượt sau mở cuộc chat mới với đủ ngữ cảnh (đúng đường `threadUnavailable` sẵn có).
extension AIRuntimeCoordinator {
    /// Tạo stream cho một lượt chat theo provider của `config` — giữ nguyên thứ tự rẽ nhánh cũ.
    func makeChatStream(
        config: AIConfiguration,
        messages: [OpenAIChatRequest.Message],
        session: AIChatSession
    ) async -> AsyncThrowingStream<AIChatStreamEvent, Error> {
        if config.activeProfile.isGeminiWeb {
            // Nối tiếp một cuộc chat Gemini cho mỗi phiên chat của app (1.3.514).
            return textEvents(await GeminiWebClient.shared.sendConversationStreaming(
                config: config,
                messages: messages,
                sessionId: session.id
            ))
        }
        if config.activeProfile.isGoogleAIMode {
            // Nối tiếp một cuộc chat Chế độ AI của Google cho mỗi phiên chat của app (1.3.609).
            return textEvents(await GoogleAIModeClient.shared.sendConversationStreaming(
                config: config,
                messages: messages,
                sessionId: session.id
            ))
        }
        if config.activeProfile.isChatGPTWeb {
            // Trang ChatGPT (1.3.971): hỏi tiếp trong trang đang mở, không thì mở cuộc chat mới.
            return textEvents(await ChatGPTWebClient.shared.sendConversationStreaming(
                config: config,
                messages: messages,
                sessionId: session.id
            ))
        }
        if config.activeProfile.apiFormat == "anthropic" {
            return await AnthropicClient.shared.sendChatStreaming(config: config, messages: messages)
        }
        return await OpenAIClient.shared.sendChatStreaming(config: config, messages: messages)
    }

    /// Provider web chỉ trả chữ: bọc thành sự kiện luồng chung.
    private func textEvents(_ stream: AsyncThrowingStream<String, Error>) -> AsyncThrowingStream<AIChatStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    for try await text in stream { continuation.yield(.text(text)) }
                    continuation.yield(.finished(.completed))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Lượt chat Chế độ AI bị Google giới hạn ⇒ tráo sang tài khoản Google kế tiếp **trong cùng provider**. Trả `true` để
    /// gửi lại lượt đó; `false` = không chuyển được (hết tài khoản / tráo hỏng / lỗi không phải giới hạn hạn mức).
    ///
    /// Chỉ gọi khi lượt chưa phát chữ nào — đang có chữ mà tráo thì người dùng thấy câu trả lời bị đứt rồi viết lại.
    func rotateGoogleAccount(
        after error: Error,
        rotation: GoogleAccountRotation,
        session: AIChatSession
    ) async -> Bool {
        guard let googleError = error as? GoogleAIModeError,
              rotation.config.activeProfile.isGoogleAIMode,
              rotation.treatsAsRateLimit(googleError),
              let account = rotation.rotateToNextAccount(),
              await GoogleSessionSwitcher.shared.apply(account: account) else { return false }
        GoogleAIModeConversationStore.delete(sessionId: session.id)
        await GoogleAIModeTurnQueue.shared.clearRateLimitBlock()
        AppLogger.shared.log("❌ 🤖 [AIMode] Chat bị Google giới hạn (\(googleError.localizedDescription)) — tráo sang tài khoản \"\(account.label)\", mở cuộc chat mới")
        return true
    }
}
