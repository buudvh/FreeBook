import Foundation

/// Một lượt chat dạng luồng của Trợ lý AI — tách khỏi `AIRuntimeCoordinator.swift` theo mẫu `X+Feature.swift`.
extension AIRuntimeCoordinator {
    /// Bắt đầu streaming phản hồi hội thoại cho một truyện — chỉ thay tác vụ cũ của **chính truyện đó**.
    ///
    /// Lỗi trước khi có chữ nào ⇒ `onError`. Lỗi khi đã có chữ ⇒ **giữ phần đã nhận**, gắn `notice = .interrupted` và đi
    /// `onComplete` như thường.
    func startChatStreaming(
        config: AIConfiguration,
        messages: [OpenAIChatRequest.Message],
        session: AIChatSession,
        bookId: String,
        bookTitle: String,
        assistantMsgId: UUID,
        toolbox: AIBookToolbox?,
        onDelta: @escaping (String) -> Void,
        onComplete: @escaping (String, AIChatMessage.Notice?) -> Void,
        onError: @escaping (String) -> Void
    ) {
        let runId = beginRun(bookId: bookId, bookTitle: bookTitle, taskTitle: Self.chatTaskTitle, session: session)
        let providerName = config.activeProfile.name

        tasks[bookId] = Task { [weak self] in
            // Bộ xoay tài khoản Google của **lượt này** (1.3.616) — bị giới hạn thì tráo tài khoản rồi gửi lại.
            let rotation = GoogleAccountRotation(config: config)
            var accumulated = ""
            var notice: AIChatMessage.Notice?
            var hasActions = false
            do {
                attempts: while true {
                    guard let stream = await self?.makeChatStream(config: config, messages: messages, session: session, toolbox: toolbox) else { return }
                    accumulated = ""
                    var lastUIUpdateTime: TimeInterval = 0
                    do {
                        for try await event in stream {
                            guard !Task.isCancelled else { break }
                            switch event {
                            case .text(let delta):
                                accumulated += delta
                            case .step(let step):
                                self?.noteToolStep(step, runId: runId, bookId: bookId, messageId: assistantMsgId)
                                continue
                            case .action(let action):
                                hasActions = true
                                self?.noteAction(action, runId: runId, bookId: bookId, messageId: assistantMsgId)
                                continue
                            case .finished(let truncated):
                                if truncated { notice = .truncated }
                                continue
                            }
                            let now = Date().timeIntervalSinceReferenceDate
                            guard now - lastUIUpdateTime >= 0.05 else { continue }
                            lastUIUpdateTime = now
                            guard let self, self.isCurrentRun(runId, bookId: bookId) else { break }
                            let text = accumulated
                            self.updateMessage(assistantMsgId, bookId: bookId) { $0.content = text }
                            onDelta(text)
                        }
                    } catch {
                        guard !Task.isCancelled else { return }
                        // Đang có chữ thì không gửi lại: câu trả lời sẽ bị viết lại từ đầu. Giữ phần đã nhận.
                        guard Self.isBlank(accumulated) else {
                            AppLogger.shared.log("❌ 🤖 [AI] \(providerName) đứt giữa câu trả lời sau \(accumulated.count) ký tự: \(error.localizedDescription)")
                            notice = .interrupted
                            break attempts
                        }
                        guard let coordinator = self,
                              await coordinator.rotateGoogleAccount(after: error, rotation: rotation, session: session) else {
                            throw error
                        }
                        continue attempts
                    }
                    break
                }

                guard !Task.isCancelled else { return }

                // Phản hồi rỗng là lỗi, không phải hoàn tất: tin trợ lý rỗng bị màn AI ẩn đi, người dùng
                // sẽ không thấy gì (lỗi thật 1.3.506). Ném để rơi vào nhánh `catch` bên dưới.
                if Self.isBlank(accumulated), hasActions { accumulated = "Đề xuất ở thẻ bên dưới." }
                guard !Self.isBlank(accumulated) else {
                    throw AIEmptyResponseError(providerName: providerName)
                }
                AppLogger.shared.log("🤖 [AI] \(providerName) trả lời xong, \(accumulated.count) ký tự\(notice.map { " (\($0.rawValue))" } ?? "")")
                onComplete(accumulated, notice)
                self?.finishChat(
                    runId: runId, bookId: bookId, bookTitle: bookTitle, messageId: assistantMsgId,
                    content: accumulated, notice: notice, failed: false
                )
            } catch {
                guard !Task.isCancelled else { return }
                AppLogger.shared.log("❌ 🤖 [AI] \(providerName) lỗi: \(error.localizedDescription)")
                onError(error.localizedDescription)
                self?.finishChat(
                    runId: runId, bookId: bookId, bookTitle: bookTitle, messageId: assistantMsgId,
                    content: "Lỗi phản hồi: \(error.localizedDescription)", notice: nil, failed: true
                )
            }
        }
    }

    /// Bước tra cứu mới hoặc bản cập nhật của bước cùng `id`.
    private func noteToolStep(_ step: AIToolStep, runId: UUID, bookId: String, messageId: UUID) {
        guard isCurrentRun(runId, bookId: bookId) else { return }
        updateMessage(messageId, bookId: bookId) { message in
            var steps = message.toolSteps ?? []
            if let index = steps.firstIndex(where: { $0.id == step.id }) {
                steps[index] = step
            } else {
                steps.append(step)
            }
            message.toolSteps = steps
        }
    }

    private func noteAction(_ action: AIHarnessAction, runId: UUID, bookId: String, messageId: UUID) {
        guard isCurrentRun(runId, bookId: bookId) else { return }
        updateMessage(messageId, bookId: bookId) { $0.harnessActions = ($0.harnessActions ?? []) + [action] }
    }

    /// Lệnh nhanh chạy trên máy (`AIQuickCommand`), không gọi AI. Đi cùng vòng đời với lượt chat: nút dừng, lưu lịch sử,
    /// đóng màn giữa chừng vẫn xong. Màn AI nhận kết quả qua `runs`.
    func startQuickCommand(
        _ command: AIQuickCommand,
        session: AIChatSession,
        bookId: String,
        bookTitle: String,
        translates: Bool,
        convertsTraditional: Bool,
        messageId: UUID
    ) {
        let runId = beginRun(bookId: bookId, bookTitle: bookTitle, taskTitle: "Đang chạy lệnh nhanh", session: session)
        tasks[bookId] = Task { [weak self] in
            let answer = await AIQuickCommandRunner.run(
                command, bookId: bookId, translates: translates, convertsTraditional: convertsTraditional
            )
            guard !Task.isCancelled else { return }
            self?.finishChat(
                runId: runId, bookId: bookId, bookTitle: bookTitle, messageId: messageId,
                content: answer, notice: nil, failed: false
            )
        }
    }

    /// Ghi trạng thái cuối của lượt vào phiên, lưu, rồi báo toast nếu màn AI của truyện không mở.
    private func finishChat(
        runId: UUID,
        bookId: String,
        bookTitle: String,
        messageId: UUID,
        content: String,
        notice: AIChatMessage.Notice?,
        failed: Bool
    ) {
        guard isCurrentRun(runId, bookId: bookId) else { return }
        updateMessage(messageId, bookId: bookId) {
            $0.content = content
            $0.notice = notice
            $0.isStreaming = false
        }
        saveRunSession(bookId: bookId)
        let message: String
        if failed {
            message = "AI phản hồi thất bại."
        } else {
            message = notice == .interrupted ? "AI trả lời dở vì mất kết nối." : "AI đã hoàn tất phản hồi!"
        }
        let toast = toastText(message, bookId: bookId, bookTitle: bookTitle)
        let isPresented = presentedAIBookId == bookId
        finishRun(bookId: bookId, outcome: failed ? .failed : .finished)
        if !isPresented {
            ToastManager.shared.show(message: toast, type: failed || notice == .interrupted ? .error : .success)
        }
    }

    private static func isBlank(_ text: String) -> Bool {
        text.allSatisfy(\.isWhitespace)
    }
}
