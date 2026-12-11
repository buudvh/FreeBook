import SwiftUI

/// Một ô của bong bóng hành động khi bôi đen: icon 15pt trên, nhãn 7pt đậm dưới, chữ trắng trên nền tối. Dùng chung cho
/// bong bóng hai hàng của Reader (`FloatingSelectionMenu`) và bong bóng một hàng của màn đọc diễn đàn / tin tức
/// (`ForumNewsSelectionMenu`, 1.3.1286) — sửa kiểu ô ở đây là hai bong bóng đổi cùng nhau.
///
/// Nhãn giới hạn ~4 ký tự: font 7pt trong ô rộng 52pt, dài hơn là bị `lineLimit(1)` cắt.
struct SelectionMenuItemLabel<Icon: View>: View {
    let label: String
    @ViewBuilder let icon: () -> Icon

    var body: some View {
        VStack(spacing: 4) {
            icon()

            Text(label)
                .font(.system(size: 7, weight: .bold))
                .lineLimit(1)
                .frame(height: 15, alignment: .center)
                .frame(maxWidth: .infinity)
        }
        .foregroundColor(.white)
    }
}

extension SelectionMenuItemLabel where Icon == AnyView {
    /// Icon SF Symbol.
    init(systemImage: String, label: String) {
        self.label = label
        self.icon = {
            AnyView(
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(height: 15)
            )
        }
    }

    /// Icon Lucide (`AppGlyph`) — cùng khung 15pt với SF Symbol.
    init(glyph: AppGlyph, label: String) {
        self.label = label
        self.icon = { AnyView(glyph.image(size: 15)) }
    }
}

extension View {
    /// Nền + viền của bong bóng hành động khi bôi đen (Reader và diễn đàn / tin tức).
    func selectionMenuBubble() -> some View {
        background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(red: 0.1, green: 0.1, blue: 0.12).opacity(0.92))
                .shadow(color: Color.black.opacity(0.24), radius: 6, x: 0, y: 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }
}
