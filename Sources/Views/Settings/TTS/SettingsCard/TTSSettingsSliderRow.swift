import SwiftUI

/// Hàng **thanh trượt** của màn Cài đặt TTS kiểu thẻ (2026-12-05, mockup anh Bửu duyệt): dòng trên "Tiêu đề … 1,2×", dòng
/// dưới nút − · thanh trượt · nút +, và (tuỳ hàng) một dòng số / cảnh báo **cao cố định** bên dưới — dòng đó luôn có mặt,
/// chỉ thay chữ tại chỗ, nên hàng không bao giờ đổi chiều cao khi kéo.
///
/// Dải và bước do nơi gọi truyền từ chính sách của engine (`TTSSpeedPolicy`, `VieNeuSynthesisPolicy`, `VttsTTSService`…).
/// Nút − / + làm tròn theo `decimals` rồi kẹp vào dải trước khi ghi (bước 0,1 / 0,05 cộng dồn số thực ra kiểu
/// 1.2000000000000002). Hai nút nằm trong hàng của `Form` ⇒ `.buttonStyle(.borderless)`, không thì chạm một nút là kích
/// hoạt cả hai.
struct TTSSettingsSliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    /// Số chữ số thập phân của giá trị hiện ra — cũng là độ làm tròn khi bấm − / +.
    let decimals: Int
    /// Dòng dưới thanh; `nil` ⇒ hàng không có dòng này.
    let footer: Text?
    /// Chữ số ở cuối dòng trên; `nil` ⇒ kiểu hệ số "1,2×" (`multiplierText`). Thẻ Âm lượng truyền "100%" (1.3.1285).
    let valueText: ((Double) -> String)?

    init(
        _ title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        decimals: Int,
        footer: Text? = nil,
        valueText: ((Double) -> String)? = nil
    ) {
        self.title = title
        _value = value
        self.range = range
        self.step = step
        self.decimals = decimals
        self.footer = footer
        self.valueText = valueText
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(valueText?(value) ?? Self.multiplierText(value, decimals: decimals))
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
            }
            HStack(spacing: 10) {
                stepButton(systemName: "minus", label: "Giảm \(title.lowercased())", delta: -step)
                Slider(value: $value, in: range, step: step)
                    .accessibilityLabel(title)
                stepButton(systemName: "plus", label: "Tăng \(title.lowercased())", delta: step)
            }
            if let footer {
                // Màu / cỡ gắn sau `lineLimit` (mức View) ⇒ chỉ là mặc định: phần chữ tự tô màu (cảnh báo cam) giữ màu riêng.
                footer
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 18, maxHeight: 18, alignment: .leading)
            }
        }
        .padding(.vertical, 5)
    }

    private func stepButton(systemName: String, label: String, delta: Double) -> some View {
        let atEdge = delta < 0 ? value <= range.lowerBound + 0.0001 : value >= range.upperBound - 0.0001
        return Button { nudge(by: delta) } label: {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.primary)
                .frame(width: 30, height: 30)
                .background(Circle().fill(Color.primary.opacity(0.1)))
                .contentShape(Circle())
        }
        .buttonStyle(.borderless)
        .disabled(atEdge)
        .opacity(atEdge ? 0.4 : 1)
        .accessibilityLabel(label)
    }

    private func nudge(by delta: Double) {
        let scale = pow(10, Double(decimals))
        let next = ((value + delta) * scale).rounded() / scale
        value = min(range.upperBound, max(range.lowerBound, next))
    }

    /// "1,2×" — dấu phẩy thập phân + dấu nhân như chữ trong mockup.
    static func multiplierText(_ value: Double, decimals: Int) -> String {
        String(format: "%.\(decimals)f", value).replacingOccurrences(of: ".", with: ",") + "×"
    }
}
