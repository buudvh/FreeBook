import SwiftUI

/// Thẻ ô nhập **2 dòng** kiểu panel Dịch (1.3.1210 — các màn thêm / sửa vẽ lại theo khuôn thẻ): ô chữ luôn giữ đủ hai
/// dòng (`lineLimit(2, reservesSpace: true)`), nút dán (`AppGlyph.paste`) và xoá **luôn có mặt** — rỗng thì xoá mờ đi chứ
/// không biến mất, nên thẻ không đổi bề ngang / chiều cao theo thao tác (luật thiết kế (1) ở `ui-conventions.md`).
///
/// `label` (tuỳ chọn) là nhãn nhỏ đầu thẻ cùng cột với `.definitionRowLabel()`. `singleLine` = gõ / dán xuống dòng bị gỡ
/// (phiên âm, chuỗi thay thế đọc theo một dòng).
struct DefinitionTextCard: View {
    let placeholder: String
    @Binding var text: String
    var label: String? = nil
    var singleLine = true
    var isError = false
    var font: Font = .body
    /// `false` ⇒ chỉ hàng ô nhập, không nền thẻ — chỗ gọi tự bọc thẻ để thêm hàng con (vd công tắc "Kích hoạt thay thế").
    var isCardStyled = true

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if let label {
                Text(label)
                    .definitionRowLabel()
                    .padding(.top, 7)
            }
            TextField(placeholder, text: $text, axis: .vertical)
                .font(font)
                .lineLimit(2, reservesSpace: true)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.top, 4)
                .onChange(of: text) { _, newValue in
                    guard singleLine, newValue.contains("\n") || newValue.contains("\r") else { return }
                    text = Self.joinedLine(newValue)
                }
            iconButton(accessibility: "Dán từ clipboard", action: paste) {
                AppGlyph.paste.image(size: 17)
            }
            iconButton(accessibility: "Xoá", isDisabled: text.isEmpty, action: { text = "" }) {
                Image(systemName: "xmark.circle.fill")
            }
        }
        .padding(.leading, 11)
        .padding(.trailing, 4)
        .padding(.vertical, 5)
        .frame(minHeight: 58, alignment: .top)
        .modifier(CardStyle(isEnabled: isCardStyled, isError: isError))
    }

    private struct CardStyle: ViewModifier {
        let isEnabled: Bool
        let isError: Bool

        func body(content: Content) -> some View {
            if isEnabled {
                content
                    .definitionCard()
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.red.opacity(isError ? 0.7 : 0), lineWidth: 1)
                    )
            } else {
                content
            }
        }
    }

    private func iconButton<Icon: View>(
        accessibility: String,
        isDisabled: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        Button(action: action) {
            icon()
                .foregroundColor(.secondary)
                .frame(width: 32, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.35 : 1)
        .accessibilityLabel(accessibility)
    }

    private func paste() {
        guard let pasted = UIPasteboard.general.string,
              !pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            ToastManager.shared.show(message: "Không có nội dung trong clipboard", type: .info)
            return
        }
        text = singleLine ? Self.joinedLine(pasted) : pasted
    }

    private static func joinedLine(_ value: String) -> String {
        value.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
    }
}
