import SwiftUI

/// Duyệt / bỏ đề xuất sửa dữ liệu của AI (`ReaderAIActionPlanCardView`), và kể lại kết quả cho AI ở lượt sau.
extension ReaderAIFullScreenView {
    /// Người dùng đồng ý: ghi từng mục rồi cập nhật trạng thái thật (đã lưu / lỗi) lên đúng thẻ.
    internal func approveActions(_ actions: [AIHarnessAction], in messageId: UUID) {
        let pending = actions.filter { $0.status == .pendingReview }
        guard !pending.isEmpty else { return }
        for action in pending { setStatus(.approved, of: action.id, in: messageId) }
        Task { @MainActor in
            for action in pending {
                let done = await AIHarnessService.shared.perform(action, bookId: bookId)
                updateAction(action.id, in: messageId) { $0 = done }
            }
            AIChatHistoryStore.shared.saveSession(currentSession, for: bookId)
        }
    }

    internal func rejectActions(_ actions: [AIHarnessAction], in messageId: UUID) {
        for action in actions where action.status == .pendingReview {
            setStatus(.rejected, of: action.id, in: messageId)
        }
        AIChatHistoryStore.shared.saveSession(currentSession, for: bookId)
    }

    /// Các đề xuất gần đây và người đọc đã quyết thế nào — để AI không đề xuất lại hay nói sai là đã lưu.
    internal var actionOutcomeContext: String {
        let recent = currentSession.messages.suffix(8).flatMap { $0.harnessActions ?? [] }.suffix(20)
        guard !recent.isEmpty else { return "" }
        let rows = recent.map { action in
            let state: String
            switch action.status {
            case .pendingReview, .approved: state = "chờ người đọc duyệt"
            case .executed:
                switch action.type {
                case .downloadChapters: state = action.detail
                case .runTool: state = "đã chạy: \(action.detail)"
                default: state = "đã lưu"
                }
            case .rejected: state = "người đọc đã bỏ"
            case .failed:
                switch action.type {
                case .downloadChapters: state = "tải lỗi: \(action.detail)"
                case .runTool: state = "chạy lỗi: \(action.detail)"
                default: state = "lưu lỗi"
                }
            }
            return "- \(action.title): \(state)"
        }
        return "\n\n[Đề xuất gần đây của bạn]:\n" + rows.joined(separator: "\n")
    }

    private func setStatus(_ status: AIHarnessAction.ActionStatus, of actionId: UUID, in messageId: UUID) {
        updateAction(actionId, in: messageId) { $0.status = status }
    }

    private func updateAction(_ actionId: UUID, in messageId: UUID, _ change: (inout AIHarnessAction) -> Void) {
        guard let row = currentSession.messages.firstIndex(where: { $0.id == messageId }),
              var actions = currentSession.messages[row].harnessActions,
              let index = actions.firstIndex(where: { $0.id == actionId }) else { return }
        change(&actions[index])
        currentSession.messages[row].harnessActions = actions
    }
}
