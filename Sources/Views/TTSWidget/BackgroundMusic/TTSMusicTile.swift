import SwiftUI

/// Ô chọn tiếng nền: icon trên, tên giữa, dòng trạng thái dưới (dung lượng chưa tải / đang tải; luôn giữ chỗ để ô không
/// đổi cao). Đang chọn ⇒ viền và chữ màu nhấn.
struct TTSMusicTile: View {
    static let height: CGFloat = 92

    let title: String
    let systemImage: String
    var status = ""
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 21, weight: .semibold))
                    .frame(height: 26)
                Text(title)
                    .font(.footnote)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(status.isEmpty ? " " : status)
                    .font(.caption)
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.primary.opacity(0.08)))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
            }
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.borderless)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
