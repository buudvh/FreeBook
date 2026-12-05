import SwiftUI

/// Tiêu đề mục của màn **Cài đặt TTS** kiểu thẻ (2026-12-05, mockup anh Bửu duyệt): chữ tiêu đề (Form tự viết hoa, 13 pt màu
/// phụ), nút "?" mở popover giải thích (`SectionHelpButton` — không có đoạn giải thích thì không có nút), và — khi có
/// `onReset` — icon ↺ màu nhấn ở mép phải để đặt lại các giá trị của mục.
///
/// Nằm trong `header:` của `Section` thuộc `Form` ⇒ nút ↺ dùng `.buttonStyle(.borderless)` để bấm riêng được.
struct TTSSettingsSectionHeader: View {
    let title: String
    let help: [LocalizedStringKey]
    let resetLabel: String
    let onReset: (() -> Void)?

    init(_ title: String, help: [LocalizedStringKey] = [], resetLabel: String = "", onReset: (() -> Void)? = nil) {
        self.title = title
        self.help = help
        self.resetLabel = resetLabel
        self.onReset = onReset
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
            if !help.isEmpty {
                SectionHelpButton(accessibilityLabel: "Giải thích \(title)", paragraphs: help)
            }
            Spacer(minLength: 0)
            if let onReset {
                Button(action: onReset) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.accentColor)
                        .frame(width: 30, height: 30, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(resetLabel)
            }
        }
    }
}
