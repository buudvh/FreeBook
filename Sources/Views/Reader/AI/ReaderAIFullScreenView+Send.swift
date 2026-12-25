import Foundation

/// Gửi một lượt chat của Trợ lý AI: hỏi mới, viết tiếp câu bị cắt, trả lời lại câu bị đứt.
extension ReaderAIFullScreenView {
    internal func sendUserMessage(promptOverride: String? = nil) {
        let textToSend = (promptOverride ?? inputText).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !textToSend.isEmpty, !isStreaming else { return }

        // Lệnh nhanh chạy trên máy, không cần provider có model.
        let quickCommand = AIQuickCommand(text: textToSend)
        guard quickCommand != nil || ensureModelSelected() else { return }

        inputText = ""
        let userMsg = AIChatMessage(role: .user, content: textToSend)
        currentSession.messages.append(userMsg)

        if currentSession.title == "Phiên chat mới" {
            currentSession.title = String(textToSend.prefix(24))
        }

        if let quickCommand {
            runQuickCommand(quickCommand)
        } else {
            startReply(to: userMsg)
        }
    }

    /// Provider mới chưa Load model thì không có gì để gọi: báo chỗ cần vào thay vì gửi đi rồi nhận lỗi API.
    internal func ensureModelSelected() -> Bool {
        guard selectedModel.isEmpty else { return true }
        ToastManager.shared.show(message: "Provider này chưa có model. Vào Cài đặt AI để load model.", type: .error)
        return false
    }

    /// "Viết tiếp" câu trả lời bị cắt vì giới hạn độ dài: hỏi tiếp một lượt, phần đã có giữ nguyên.
    internal func continueAnswer(of messageId: UUID) {
        guard !isStreaming, !isBatchExtracting,
              let idx = currentSession.messages.firstIndex(where: { $0.id == messageId }) else { return }
        currentSession.messages[idx].notice = nil
        sendUserMessage(promptOverride: "Viết tiếp từ đúng chỗ câu trả lời trên bị cắt, không lặp lại phần đã viết.")
    }

    /// "Trả lời lại" câu bị đứt mạng: bỏ phần dở dang rồi hỏi lại đúng câu hỏi trước nó.
    internal func regenerateAnswer(of messageId: UUID) {
        guard !isStreaming, !isBatchExtracting, ensureModelSelected(),
              let idx = currentSession.messages.firstIndex(where: { $0.id == messageId }),
              let question = currentSession.messages[..<idx].last(where: { $0.role == .user }) else { return }
        currentSession.messages.remove(at: idx)
        startReply(to: question)
    }

    /// Thêm tin trợ lý đang chạy rồi gửi lượt chat trả lời `userMsg` (đã nằm trong phiên).
    private func startReply(to userMsg: AIChatMessage) {
        currentSession.model = selectedModel
        currentSession.mode = selectedMode
        currentSession.providerProfileId = selectedProfileId
        missingModelName = nil

        let assistantMsgId = UUID()
        let placeholderMsg = AIChatMessage(id: assistantMsgId, role: .assistant, content: "", isStreaming: true)
        currentSession.messages.append(placeholderMsg)
        AIChatHistoryStore.shared.saveSession(currentSession, for: bookId)

        var config = AISettingsStore.shared.loadConfiguration()
        if let profile = config.profiles.first(where: { $0.id == selectedProfileId }) {
            config.activeProfileId = profile.id
        }
        config.selectedModel = selectedModel
        // Gemini Web + bật "Lưu chat vào lịch sử Gemini" (1.3.524), và Chế độ AI của Google (1.3.609): provider tự giữ
        // hội thoại của phiên ⇒ không gom tóm tắt ngữ cảnh cũ lẫn cửa sổ tin gần nhất vào prompt, kể cả khi phải mở cuộc
        // chat mới (provider không biết các lượt trước — đánh đổi đã chấp nhận).
        // Gemini Web chế độ khách (1.3.977) không giữ được hội thoại (cuộc chat khách mất khi nạp lại trang) ⇒ gom như thường.
        let geminiKeepsHistory = (config.activeProfile.isGeminiWeb && GeminiWebConversationStore.saveToHistory && !GeminiWebGuestMode.isLikelyGuest)
            || config.activeProfile.isGoogleAIMode

        // 1. Nạp từ điển Name riêng và VP riêng của truyện
        let bookDictContext = AIBookDataInspector.shared.fetchBookDictionaryContext(
            bookId: bookId,
            currentRawText: currentChapterRawContent
        )

        // 2. Nạp Trí nhớ tổng & Trí nhớ dài hạn của truyện
        let globalMem = BookAIMemoryStore.shared.loadGlobalMemory().trimmingCharacters(in: .whitespacesAndNewlines)
        let globalContext = globalMem.isEmpty ? "" : "\n\n[Trí nhớ tổng / Quy tắc AI toàn cục]:\n\(globalMem)"
        let bookMemory = BookAIMemoryStore.shared.loadMemory(for: bookId)
        let memoryContext = bookMemory.contextText(throughChapterIndex: chapterIndex)

        // 3. Nạp Tóm tắt ngữ cảnh cũ của session nếu đã compact
        let summaryContext = (!geminiKeepsHistory && currentSession.contextSummary?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? "\n\n[Tóm tắt ngữ cảnh các lượt trao đổi trước]:\n\(currentSession.contextSummary!)"
            : ""

        // 4. Nội dung raw của chương hiện tại
        let rawContext = currentChapterRawContent.isEmpty
            ? ""
            : "\n\nNội dung raw chương hiện tại:\n\(currentChapterRawContent.prefix(8000))"

        let systemInstruction = "\(config.systemPrompt)\nChế độ: \(selectedMode.title).\(globalContext)\(bookDictContext)\(memoryContext)\(summaryContext)\(actionOutcomeContext)\(rawContext)"
        var chatMessages: [OpenAIChatRequest.Message] = [
            OpenAIChatRequest.Message(role: "system", content: systemInstruction)
        ]

        // 5. Cửa sổ trượt tin nhắn hội thoại (nếu > 12 tin nhắn, gửi 6 tin nhắn gần nhất kèm summary).
        //    Gemini giữ lịch sử ⇒ chỉ gửi tin hiện tại.
        let messagesToSend = currentSession.messages.filter { $0.id != assistantMsgId }
        let recentMessages = geminiKeepsHistory
            ? [userMsg]
            : (messagesToSend.count > 6 ? Array(messagesToSend.suffix(6)) : messagesToSend)
        for m in recentMessages {
            chatMessages.append(OpenAIChatRequest.Message(role: m.role.rawValue, content: m.content))
        }

        // Hai câu hỏi gần nhất: hỏi tiếp ("còn ai nữa?", "viết tiếp") vẫn được xem chương vừa nhắc ở câu trước.
        let question = currentSession.messages.filter { $0.role == .user }.suffix(2).map(\.content).joined(separator: "\n")
        let sources = AISourceSession(question: question, knownItems: foundSourceItems, knownLinks: foundWebLinks)
        isStreaming = true
        let sessionSnapshot = currentSession
        let configSnapshot = config

        AIRuntimeCoordinator.shared.startChatStreaming(
            config: config,
            messages: chatMessages,
            session: currentSession,
            bookId: bookId,
            bookTitle: bookTitle,
            assistantMsgId: assistantMsgId,
            toolbox: AIBookToolbox(
                bookId: bookId,
                scope: AIReadingScope(currentChapterIndex: chapterIndex, question: question),
                mode: selectedMode,
                convertsTraditional: convertsTraditionalToSimplified,
                sources: sources,
                extensionTools: AIExtensionToolCatalog.activeTools(for: sources)
            ),
            onDelta: { [self] (delta: String) in
                Task { @MainActor in
                    if let idx = self.currentSession.messages.firstIndex(where: { $0.id == assistantMsgId }) {
                        self.currentSession.messages[idx].content = delta
                    }
                }
            },
            onComplete: { [self] (finalContent: String, notice: AIChatMessage.Notice?) in
                Task { @MainActor in
                    if let idx = self.currentSession.messages.firstIndex(where: { $0.id == assistantMsgId }) {
                        self.currentSession.messages[idx].isStreaming = false
                        self.currentSession.messages[idx].content = finalContent
                        self.currentSession.messages[idx].notice = notice
                    }
                    self.isStreaming = false
                    self.currentSession.updatedAt = Date()
                    AIChatHistoryStore.shared.saveSession(self.currentSession, for: self.bookId)

                    // Tự động kiểm tra và compact ngữ cảnh nền nếu vượt ngưỡng
                    Task.detached {
                        if let newSummary = await AIContextCompactor.shared.compactSessionIfNeeded(
                            session: sessionSnapshot,
                            config: configSnapshot
                        ) {
                            await MainActor.run {
                                if self.currentSession.id == sessionSnapshot.id {
                                    self.currentSession.contextSummary = newSummary
                                    AIChatHistoryStore.shared.saveSession(self.currentSession, for: self.bookId)
                                }
                            }
                        }
                    }
                }
            },
            onError: { [self] (errorDesc: String) in
                Task { @MainActor in
                    if let idx = self.currentSession.messages.firstIndex(where: { $0.id == assistantMsgId }) {
                        self.currentSession.messages[idx].content = "Lỗi phản hồi: \(errorDesc)"
                        self.currentSession.messages[idx].isStreaming = false
                    }
                    self.isStreaming = false
                }
            }
        )
    }
}
