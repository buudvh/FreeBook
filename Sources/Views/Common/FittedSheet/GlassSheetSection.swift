import SwiftUI

/// Một **nhóm ô** của sheet kính đo trước (1.3.1196) — thay `Section` của `List` / `Form`: tiêu đề nhóm nhỏ màu phụ (chữ hoặc
/// view, vd `SectionHelpHeader`) rồi các ô cách nhau 6. Mỗi ô tự gắn `.glassSheetCell()` (ô bo góc nền mờ như hàng của sheet
/// hub — `AppGlassSheetModifier.rowFill`), nên nhóm không vẽ nền chung, không có đường kẻ giữa ô.
struct GlassSheetSection<Header: View, Content: View>: View {
    let header: Header
    let content: Content

    init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Header) {
        self.content = content()
        self.header = header()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
            VStack(spacing: 6) {
                content
            }
        }
    }
}

extension GlassSheetSection where Header == Text {
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(title) }
    }
}

extension GlassSheetSection where Header == EmptyView {
    init(@ViewBuilder content: () -> Content) {
        self.init(content: content) { EmptyView() }
    }
}

extension View {
    /// Ô của sheet kính đo trước: lề trong 14 × 8, cao tối thiểu 48, trải hết bề ngang, nền mờ bo 12 — gắn lên **nhãn** của nút
    /// (kèm `.contentShape`) để cả ô bấm được.
    func glassSheetCell() -> some View {
        padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .background(AppGlassSheetModifier.rowFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// Lề chung của thân sheet kính đo trước: ngang theo header (`HeaderMetrics.horizontalMargin`), trên 14 (chừa tay cầm),
    /// dưới 16.
    func glassSheetContentPadding() -> some View {
        padding(.horizontal, HeaderMetrics.horizontalMargin)
            .padding(.top, 14)
            .padding(.bottom, 16)
    }
}
