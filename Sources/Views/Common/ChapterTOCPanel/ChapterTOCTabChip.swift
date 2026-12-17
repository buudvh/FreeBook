import SwiftUI

/// Chip tab đầu panel mục lục, số đếm là **badge góc trên phải** chip — mục lục Reader (1.3.1371, anh Bửu duyệt mockup:
/// "Thêm badge số chương vào chip mục lục. Màu badge dùng cùng màu", "kiểu B để tiết kiệm diện tích") và mục lục truyện
/// tranh (1.3.1373, "Làm mục lục truyện tranh giống vậy luôn").
///
/// - Chip kiểu `ExtensionKindFilterBar` (chữ màu nhấn, nền nhấn ~18%, viền ~60%), chip không chọn chữ / viền theo `palette`.
/// - `count` 0 ⇒ không badge. Badge chồng ra ngoài chip ⇒ hàng chip cách nhau `spacing` và chừa `topPadding` phía trên.
/// - Cỡ gọn (1.3.1376, anh Bửu: "giảm size các chip mục ghi chú dấu trang nữa"): chữ 13pt (`.footnote`), cao 28, đệm ngang
///   10; badge 11pt, tối thiểu 16×16 (trước: 15pt / 32 / 12, badge 12pt 18×18).
/// - Badge cùng màu chip. Nền **đặc** (`baseFill` = nền sheet sau panel, rồi `palette.panelFill`) dưới lớp màu để viền chip
///   không lộ qua badge; lớp màu nhấn chỉ mờ — luật `WHITE_TINT_FILL` không cho tự tô nền màu nhấn đặc.
struct ChapterTOCTabChip: View {
    /// Khoảng giữa hai chip (rộng hơn hàng chip thường 8 vì badge chồng ra ngoài).
    static let spacing: CGFloat = 18
    /// Đệm trên hàng chip: badge nhô 8 pt khỏi mép trên chip.
    static let topPadding: CGFloat = 14

    let title: String
    let count: Int
    let isSelected: Bool
    let palette: ChapterTOCPalette
    /// Nền đặc phía sau panel (nền đọc / nền sheet) — lớp dưới cùng của badge.
    let baseFill: Color
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(isSelected ? .semibold : .regular))
                .foregroundColor(isSelected ? .accentColor : palette.secondaryText)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(Capsule().fill(isSelected ? Color.accentColor.opacity(0.18) : Color.clear))
                .overlay(Capsule().stroke(isSelected ? Color.accentColor.opacity(0.6) : palette.divider, lineWidth: 0.5))
                .overlay(alignment: .topTrailing) {
                    if count > 0 {
                        badge.offset(x: 9, y: -8)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(count > 0 ? "\(title), \(count)" : title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var badge: some View {
        Text("\(count)")
            .font(.system(size: 11, weight: .semibold))
            .monospacedDigit()
            .foregroundColor(isSelected ? .accentColor : palette.text)
            .padding(.horizontal, 6)
            .frame(minWidth: 16, minHeight: 16)
            .background {
                ZStack {
                    Capsule().fill(baseFill)
                    Capsule().fill(palette.panelFill)
                    Capsule().fill(isSelected ? Color.accentColor.opacity(0.3) : palette.fieldFill)
                }
            }
            .overlay(Capsule().stroke(isSelected ? Color.accentColor.opacity(0.6) : palette.divider, lineWidth: 0.5))
            .fixedSize()
            .accessibilityHidden(true)
    }
}
