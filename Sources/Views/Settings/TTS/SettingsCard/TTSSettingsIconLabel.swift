import SwiftUI

/// Nhãn hàng của màn **Cài đặt TTS** kiểu thẻ (2026-12-05, mockup anh Bửu duyệt): ô vuông 28 pt bo 8, nền màu nhấn mờ 18%,
/// icon màu nhấn, rồi tiêu đề. Vạch ngăn của `Form` canh theo mép trái tiêu đề (sau ô vuông) như mockup.
///
/// Icon là SF Symbol (`.system`) hoặc vài chữ (`.glyph`: "あ", "123", "1·0").
struct TTSSettingsIconLabel: View {
    enum Icon {
        case system(String)
        case glyph(String)
    }

    let title: String
    let icon: Icon

    init(_ title: String, icon: Icon) {
        self.title = title
        self.icon = icon
    }

    var body: some View {
        HStack(spacing: 12) {
            Self.tile(icon)
            Text(title)
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        }
    }

    /// Ô vuông icon — `Color.accentColor` chỉ mờ 18% (luật `WHITE_TINT_FILL` cho phép dưới 50%).
    static func tile(_ icon: Icon) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.accentColor.opacity(0.18))
            symbol(icon)
        }
        .foregroundColor(.accentColor)
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
    }

    /// Mũi `›` cuối hàng cho hàng là `Button` (mở sheet / trang không qua `NavigationLink`) — cùng dáng mũi của `NavigationLink`.
    static var disclosure: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(Color(uiColor: .tertiaryLabel))
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private static func symbol(_ icon: Icon) -> some View {
        switch icon {
        case .system(let name):
            Image(systemName: name)
                .font(.system(size: 14, weight: .semibold))
        case .glyph(let text):
            Text(text)
                .font(.system(size: text.count > 1 ? 11 : 15, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}
