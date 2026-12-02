import SwiftUI

/// Thanh tiêu đề của sheet kính **đo trước** (`glassPremeasuredSheet`, 1.3.1196) — thay `.pageTitle(_:)` + `.toolbar` của
/// `NavigationStack` (sheet đo trước không dùng `NavigationStack`: nó chiếm hết khung, không đo được). Giống tiêu đề gốc sheet
/// của `pageTitle`: chữ trái 22pt đậm, một dòng, hàng cao 44; nút phải (vd "Xong" — `.headerTextButton()`) ở `trailing`.
struct GlassSheetTitleBar<Trailing: View>: View {
    let title: String
    let trailing: Trailing

    init(_ title: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: HeaderMetrics.rowTitleFontSize, weight: .bold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                // Hàng chật (màn Sửa từ: badge + bút chì + ⧉ + Tra) ⇒ phần bên phải co trước, tiêu đề giữ đủ (1.3.1206).
                .layoutPriority(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            trailing
        }
        .frame(minHeight: HeaderMetrics.rowHeight)
    }
}

extension GlassSheetTitleBar where Trailing == EmptyView {
    init(_ title: String) {
        self.init(title) { EmptyView() }
    }
}
