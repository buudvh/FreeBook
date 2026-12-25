import SwiftUI

/// Lệnh nhanh trong khung chat (`AIQuickCommand`) và link mở chương trong câu trả lời (`AIChapterLink`).
extension ReaderAIFullScreenView {
    /// Bảng gợi ý khi gõ "/", đặt ngay trên khung nhập.
    @ViewBuilder
    internal var slashSuggestions: some View {
        let suggestions = isStreaming ? [] : AIQuickCommand.suggestions(for: inputText)
        if !suggestions.isEmpty {
            ReaderAISlashSuggestionsCard(suggestions: suggestions) { item in
                if item.needsArgument {
                    inputText = item.keyword + " "
                } else {
                    sendUserMessage(promptOverride: item.keyword)
                }
            }
            // Giữ đúng chiều cao nội dung: chỗ neo cao 0.
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Chạy lệnh nhanh: kết quả về phiên qua `AIRuntimeCoordinator.runs` như lượt chat.
    internal func runQuickCommand(_ command: AIQuickCommand) {
        let messageId = UUID()
        currentSession.messages.append(AIChatMessage(
            id: messageId, role: .assistant, content: "", isStreaming: true, quickCommand: command.kind
        ))
        AIChatHistoryStore.shared.saveSession(currentSession, for: bookId)
        isStreaming = true
        AIRuntimeCoordinator.shared.startQuickCommand(
            command,
            session: currentSession,
            bookId: bookId,
            bookTitle: bookTitle,
            translates: translatesChapterTitles,
            convertsTraditional: convertsTraditionalToSimplified,
            messageId: messageId
        )
    }

    /// Chạm link trong tin: link chương thì đóng màn AI rồi mở chương đó, link kết quả tìm thì mở trang của nó; link khác để
    /// hệ thống mở.
    internal func handleMessageLink(_ url: URL) -> OpenURLAction.Result {
        if let id = AISourceItem.id(from: url) {
            Task { @MainActor in openSourceItem(id) }
            return .handled
        }
        if let id = AIExtensionToolOutput.Link.id(from: url) {
            Task { @MainActor in openWebLink(id) }
            return .handled
        }
        guard let index = AIChapterLink.chapterIndex(from: url) else { return .systemAction }
        openChapter(index)
        return .handled
    }

    internal func openChapterPickedInMemory() {
        guard let index = chapterPickedInMemory else { return }
        chapterPickedInMemory = nil
        openChapter(index)
    }

    internal func openChapter(_ index: Int) {
        AppLogger.shared.log("🤖 [AI] Mở chương \(index + 1) từ câu trả lời")
        if let onOpenChapter {
            onOpenChapter(index)
            return
        }
        // Màn AI mở từ hub (không có Reader của truyện này bên dưới) ⇒ nhờ Kệ mở Reader.
        let payload: [String: Any] = [
            FloatingHubWindowManager.bookIdUserInfoKey: bookId,
            FloatingHubWindowManager.chapterIndexUserInfoKey: index
        ]
        AIRuntimeCoordinator.shared.dismissFullScreen {
            NotificationCenter.default.post(name: .openReaderFromNotification, object: nil, userInfo: payload)
        }
    }
}
