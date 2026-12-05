import SwiftUI

/// Hàng **stepper** của màn Cài đặt TTS kiểu thẻ và trang "Bộ đệm & tải trước" (2026-12-05, mockup anh Bửu duyệt):
/// [ô icon] tiêu đề … giá trị (màu phụ, số đều cỡ) [− | +]. Một dòng, cao cố định.
struct TTSSettingsStepperRow: View {
    let title: String
    let icon: TTSSettingsIconLabel.Icon?
    let valueText: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int

    init(
        _ title: String,
        icon: TTSSettingsIconLabel.Icon? = nil,
        valueText: String,
        value: Binding<Int>,
        range: ClosedRange<Int>,
        step: Int = 1
    ) {
        self.title = title
        self.icon = icon
        self.valueText = valueText
        _value = value
        self.range = range
        self.step = step
    }

    var body: some View {
        Stepper(value: $value, in: range, step: step) {
            HStack(spacing: 12) {
                if let icon {
                    TTSSettingsIconLabel(title, icon: icon)
                } else {
                    Text(title)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                Spacer(minLength: 6)
                Text(valueText)
                    .foregroundColor(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .accessibilityValue(valueText)
    }
}
