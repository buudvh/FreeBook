import SwiftUI

/// Cặp nút ‹ › chung một viên ở hai đầu hàng chữ gốc của panel Dịch và màn Sửa từ (1.3.1205, mockup
/// https://claude.ai/artifact/UfYyo4ohGyp4dYYSQxNewb): viên trái = nới / thu mép trái, viên phải = thu / nới mép phải.
/// Thay bốn nút tròn rời của bản cũ.
struct SelectionChevronPill: View {
    let leftLabel: String
    let left: () -> Void
    let rightLabel: String
    let right: () -> Void

    var body: some View {
        HStack(spacing: 1) {
            chevron("chevron.left", label: leftLabel, action: left)
            chevron("chevron.right", label: rightLabel, action: right)
        }
        .padding(2)
        .background(Color.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }

    private func chevron(_ systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.primary)
                .frame(width: 28, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
