import SwiftUI

/// Thẻ đề xuất sửa dữ liệu của AI (mockup https://claude.ai/artifact/U9viMyBdByhESrX6iEvsWL khung 4). Còn mục chờ duyệt thì
/// luôn có nút, kể cả khi người dùng vừa đổi chế độ: Plan duyệt cả nhóm một lần, còn lại duyệt từng mục.
struct ReaderAIActionPlanCardView: View {
    let actions: [AIHarnessAction]
    let mode: AIHarnessMode
    /// AI còn đang trả lời ⇒ chưa cho bấm (tin đang được cập nhật).
    let isLocked: Bool
    let onApprove: ([AIHarnessAction]) -> Void
    let onReject: ([AIHarnessAction]) -> Void

    var body: some View {
        let pending = actions.filter { $0.status == .pendingReview }
        VStack(alignment: .leading, spacing: 12) {
            Text(header(isPending: !pending.isEmpty))
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.orange)

            ForEach(actions) { action in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(action.title)
                            .font(.callout.weight(.semibold))
                        Spacer(minLength: 8)
                        if let status = statusLabel(action) {
                            Label(status.text, systemImage: status.icon)
                                .font(.caption)
                                .foregroundColor(status.color)
                        }
                    }
                    if !action.detail.isEmpty {
                        Text(action.detail)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                    if mode != .plan, action.status == .pendingReview {
                        buttons(approveTitle: "Đồng ý", [action])
                    }
                }
            }

            if let note = pending.lazy.compactMap({ $0.payload[AIHarnessAction.approvalNoteKey] }).first {
                Text(note)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            if mode == .plan, !pending.isEmpty {
                buttons(approveTitle: pending.count == 1 ? "Đồng ý" : "Đồng ý cả \(pending.count) mục", pending)
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.orange.opacity(0.5), lineWidth: 1))
    }

    private func buttons(approveTitle: String, _ targets: [AIHarnessAction]) -> some View {
        HStack(spacing: 8) {
            Button(approveTitle) { onApprove(targets) }
                .buttonStyle(.appFilled(.orange))
            Button("Bỏ") { onReject(targets) }
                .buttonStyle(.appFilled(Color(uiColor: .systemGray3)))
        }
        .disabled(isLocked)
    }

    private func header(isPending: Bool) -> String {
        if actions.allSatisfy({ $0.type == .downloadChapters }) { return isPending ? "AI xin tải chương" : "Tải chương" }
        if actions.allSatisfy({ $0.type == .runTool }) { return isPending ? "AI xin gửi ra ngoài" : "Gửi ra ngoài" }
        return isPending ? "AI đề xuất sửa dữ liệu truyện" : "AI sửa dữ liệu truyện"
    }

    private func statusLabel(_ action: AIHarnessAction) -> (text: String, icon: String, color: Color)? {
        let words: (running: String, done: String, failed: String)
        switch action.type {
        case .downloadChapters: words = ("Đang tải", "Xong", "Tải lỗi")
        case .runTool: words = ("Đang chạy", "Đã gửi", "Lỗi")
        default: words = ("Đang lưu", "Đã lưu", "Lưu lỗi")
        }
        switch action.status {
        case .pendingReview: return nil
        case .approved: return (words.running, "hourglass", .secondary)
        case .executed: return (words.done, "checkmark.circle.fill", .green)
        case .rejected: return ("Đã bỏ", "xmark.circle", .secondary)
        case .failed: return (words.failed, "exclamationmark.triangle.fill", .red)
        }
    }
}
