import SwiftUI

/// Nút đỏ gộp **"↻ Lỗi | 🧭"** ở đầu panel Mục lục của Reader khi lượt cập nhật mục lục lỗi (1.3.1246, anh Bửu: "khi load
/// danh sách chương mới ở reader nếu có lỗi hãy thêm nút mở bằng browser và … thử lại như ở chi tiết", "Làm cho hiển thị lỗi
/// gọn hơn"; chọn kiểu B ở mockup https://claude.ai/artifact/R5UU5XQpFc8JAbYpKwbPvY).
///
/// - Viên thuốc cao 28 nền đỏ mờ, đứng trước nút sắp xếp (ô `accessory` của `ChapterTOCPanelHeader`); vùng chạm cao 36
///   bằng hàng tiêu đề.
/// - "↻ Lỗi" = thử lại (cùng `refreshChapters` với nút ↻ ở hàng nút cạnh bìa). La bàn = mở link lỗi trong trình duyệt;
///   đóng trình duyệt ⇒ chép cookie + tự thử lại (`.errorLinkBrowser` của `ReaderChapterListView`). Không có link (lỗi
///   trước khi gọi nguồn: thiếu tiện ích, sai đường dẫn) ⇒ chỉ còn "↻ Lỗi".
/// - Lý do lỗi chỉ ở toast — không còn dòng chữ đỏ dưới bìa. Đang thử lại ⇒ viên thuốc ẩn, nút ↻ cạnh bìa thành vòng xoay.
/// - Đỏ theo nền đọc: nền Tối đỏ sáng #FF453A (nền mờ 16 %), nền sáng / trầm ấm đỏ đậm #D70015 (nền mờ 10 %) cho đủ
///   tương phản; vạch ngăn đỏ 35 %.
struct ReaderTOCRefreshErrorPill: View {
    let theme: ReaderTheme
    let link: SourceErrorLink?
    let onRetry: () -> Void
    let onOpenLink: (SourceErrorLink) -> Void

    private static let pillHeight: CGFloat = 28
    /// Vùng chạm = chiều cao hàng tiêu đề của `ChapterTOCPanelHeader`.
    private static let hitHeight: CGFloat = 36

    private var isDark: Bool { theme == .dark }

    private var tint: Color {
        isDark
            ? Color(red: 1, green: 69 / 255, blue: 58 / 255)
            : Color(red: 215 / 255, green: 0, blue: 21 / 255)
    }

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onRetry) {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .bold))
                    Text("Lỗi")
                        .font(.system(size: 13, weight: .semibold))
                }
                .padding(.leading, 9)
                .padding(.trailing, link == nil ? 9 : 8)
                .frame(height: Self.hitHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cập nhật mục lục lỗi, bấm để thử lại")

            if let link {
                Rectangle()
                    .fill(tint.opacity(0.35))
                    .frame(width: 1, height: 14)
                Button { onOpenLink(link) } label: {
                    Image(systemName: ErrorLinkButton.systemImage)
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 32, height: Self.hitHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(ErrorLinkButton.accessibilityText)
                .accessibilityHint(link.displayText)
            }
        }
        .foregroundStyle(tint)
        .background {
            Capsule()
                .fill(tint.opacity(isDark ? 0.16 : 0.1))
                .frame(height: Self.pillHeight)
        }
        .fixedSize()
    }
}
