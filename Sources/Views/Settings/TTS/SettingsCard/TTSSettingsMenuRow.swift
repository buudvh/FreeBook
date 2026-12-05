import SwiftUI

/// Hàng **chọn một giá trị bằng menu** của màn Cài đặt TTS kiểu thẻ (2026-12-05, mockup anh Bửu duyệt): [ô icon] tiêu đề …
/// giá trị **ngắn** ⌃⌄. Menu liệt kê nhãn **đầy đủ** (dấu ✓ ở mục đang chọn) — chỉ chữ cuối hàng được rút gọn để hàng luôn
/// một dòng, cao cố định (`Picker(.menu)` của `Form` in nguyên nhãn dài, dài quá thì xuống dòng).
///
/// Nhãn của `Menu` trong `Form` mặc định nhuộm màu nhấn ⇒ màu chữ đặt tường minh.
struct TTSSettingsMenuRow<Value: Hashable>: View {
    let title: String
    let icon: TTSSettingsIconLabel.Icon?
    @Binding var selection: Value
    let options: [Value]
    let optionTitle: (Value) -> String
    let valueText: (Value) -> String

    /// `valueText` `nil` ⇒ cuối hàng hiện đúng nhãn trong menu.
    init(
        _ title: String,
        icon: TTSSettingsIconLabel.Icon? = nil,
        selection: Binding<Value>,
        options: [Value],
        optionTitle: @escaping (Value) -> String,
        valueText: ((Value) -> String)? = nil
    ) {
        self.title = title
        self.icon = icon
        _selection = selection
        self.options = options
        self.optionTitle = optionTitle
        self.valueText = valueText ?? optionTitle
    }

    var body: some View {
        let shortValue = valueText(selection)
        Menu {
            Picker(title, selection: $selection) {
                ForEach(options, id: \.self) { option in
                    Text(optionTitle(option)).tag(option)
                }
            }
            .labelsHidden()
        } label: {
            HStack(spacing: 12) {
                if let icon {
                    TTSSettingsIconLabel(title, icon: icon)
                } else {
                    Text(title)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(shortValue)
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
        .accessibilityLabel(title)
        .accessibilityValue(shortValue)
    }
}
