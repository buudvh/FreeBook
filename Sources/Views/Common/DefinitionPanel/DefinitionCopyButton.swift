import SwiftUI

/// Nút ⧉ chép chữ gốc ở góc trên phải panel Dịch / màn Sửa từ và các màn thêm / sửa kiểu panel Dịch (1.3.1205, tách riêng ở
/// 1.3.1210 để màn phiên âm / thay thế TTS / rule dịch dùng chung): `ClipboardCopier`, toast "Đã chép …"; chữ rỗng ⇒ không
/// làm gì.
struct DefinitionCopyButton: View {
    let text: String
    var accessibilityLabel = "Chép chữ gốc đang chọn"

    var body: some View {
        Button(action: copy) {
            AppGlyph.copy.image(size: 17)
                .foregroundColor(.primary)
                .frame(width: 32, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }

    private func copy() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        ClipboardCopier.copy(trimmed, message: "Đã chép \(trimmed)")
    }
}
