import SwiftUI

/// Hàng việc ở **đầu** danh sách giọng: icon + chữ màu nhấn, chevron ("Nhân bản giọng đọc", "Nhập giọng từ file …").
struct TTSVoiceListActionRow: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Section {
            Button(action: action) {
                HStack(spacing: 12) {
                    Image(systemName: systemImage)
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 36)
                    Text(title)
                        .font(.body)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .foregroundColor(.accentColor)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}
