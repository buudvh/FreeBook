import SwiftUI

/// Dòng báo dưới một câu trả lời không trọn vẹn (anh Bửu duyệt mockup https://claude.ai/artifact/U9viMyBdByhESrX6iEvsWL
/// khung 8): bị cắt vì giới hạn độ dài ⇒ "Viết tiếp", đứt mạng giữa chừng ⇒ "Trả lời lại".
struct ReaderAIAnswerNoticeRow: View {
    let notice: AIChatMessage.Notice
    let showsAction: Bool
    let onContinue: () -> Void
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text)
                .font(.footnote)
                .foregroundColor(.secondary)
            if showsAction {
                Button(action: notice == .truncated ? onContinue : onRetry) {
                    Text(notice == .truncated ? "Viết tiếp" : "Trả lời lại")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.purple)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    private var text: String {
        switch notice {
        case .truncated: return "Câu trả lời bị cắt vì chạm giới hạn độ dài."
        case .interrupted: return "Mất mạng giữa chừng. Phần đã nhận được giữ nguyên."
        }
    }
}
