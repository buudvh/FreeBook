import SwiftUI

/// Hàng dưới kết quả của lệnh nhanh: `/qt` có nút Chép và ghi rõ không gọi AI, `/names` mở từ điển của truyện.
struct ReaderAIQuickCommandFooter: View {
    let kind: AIChatMessage.QuickCommandKind
    let content: String
    let onOpenDictionary: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            switch kind {
            case .translate:
                Text("Dịch bằng từ điển trong máy, không gọi AI")
                    .font(.caption)
                    .foregroundColor(.secondary)
                button("Chép") { ClipboardCopier.copy(content) }
            case .names:
                button("Mở từ điển", action: onOpenDictionary)
            case .find:
                Text("Tìm trong máy, không gọi AI")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 12)
    }

    private func button(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundColor(.purple)
                .frame(minHeight: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
