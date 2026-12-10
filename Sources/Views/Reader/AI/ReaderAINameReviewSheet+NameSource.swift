import SwiftUI

/// Màn duyệt name dùng cho "Name từ tiện ích" (plan `2026-12-10-plan-name-extension.md`, mockup N4): nhận sẵn danh sách
/// như luồng Lọc name local (init `names:`), thêm tiêu đề của bộ, nút ⚙ Luật lọc cạnh ▼, hàng chip lọc kiểu web
/// (`ReaderAINameReviewCardView.showsAutoFilterBar`), không chip loại (bộ name không có phân loại).
extension ReaderAINameReviewSheet {
    /// Bật phần "Name từ tiện ích" cho màn duyệt.
    func nameSource(_ context: NameSourceReviewContext) -> ReaderAINameReviewSheet {
        var copy = self
        copy.nameSourceContext = context
        return copy
    }

    /// Cụm nút phải của header: ⚙ (chỉ "Name từ tiện ích") + ▼ Lưu / Xuất.
    var trailingHeaderButtons: some View {
        HStack(spacing: HeaderButtonMetrics.pairSpacing) {
            if let context = nameSourceContext {
                Button(action: context.openRules) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                        .frame(width: HeaderButtonMetrics.pairIconWidth, height: HeaderMetrics.iconFrameHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)
                .accessibilityLabel("Luật lọc")
            }
            saveMenu
        }
    }
}
