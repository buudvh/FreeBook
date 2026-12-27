import SwiftUI

/// Hàng **"Trình đọc"** dùng chung (Cài đặt TTS, Giọng dự phòng, nguồn mẫu nhân bản giọng, thuyết minh phim): cuối hàng tên
/// trình đọc, bấm ⇒ `ttsReaderEnginePickerSheet`.
struct TTSReaderEngineRow: View {
    let title: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Text("Trình đọc")
                    .foregroundColor(.primary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(title)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.secondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Trình đọc")
        .accessibilityValue(title)
    }
}
