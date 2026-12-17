import SwiftUI

/// Cột dọc **⤒ lên đầu / ⤓ xuống cuối** ở góc dưới phải danh sách mục lục — mục lục Reader (1.3.1371, anh Bửu: "thêm 2 nút
/// top/down bên phải để xuống cuối và lên đầu mục lục", "nút top/down hàng dọc") và mục lục truyện tranh (1.3.1373). Viên
/// "về chương đang đọc" của các mục lục này đứng góc trái (`ChapterTOCCurrentChapterPill.edge`).
///
/// - Bên gọi đặt cột bằng `overlay(alignment: .bottomTrailing)` của danh sách và chừa `bottomContentInset` ở lề dưới để hàng
///   cuối cuộn lên khỏi cột; bên gọi tự cuộn (đầu / cuối **theo thứ tự đang hiện**, đang tìm ⇒ đầu / cuối kết quả).
/// - Nút tròn 36, nền kính `FloatingGlassBackground` như viên; neo đĩa nghe như mọi nút nổi góc dưới phải.
struct ChapterTOCJumpButtons: View {
    static let buttonSize: CGFloat = 36
    static let spacing: CGFloat = 8
    /// Lề dưới danh sách: hàng cuối cuộn lên khỏi cột (cột cao hơn viên về chương đang đọc).
    static let bottomContentInset: CGFloat = buttonSize * 2 + spacing + ChapterTOCCurrentChapterPill.bottomInset + 8

    /// Nền phía sau tối ⇒ kính tông tối.
    let isDark: Bool
    /// Màu icon + viền mảnh.
    let tint: Color
    let onTop: () -> Void
    let onBottom: () -> Void

    var body: some View {
        VStack(spacing: Self.spacing) {
            button(systemName: "arrow.up.to.line", label: "Lên đầu mục lục", action: onTop)
            button(systemName: "arrow.down.to.line", label: "Xuống cuối mục lục", action: onBottom)
        }
        .mediaDiscAnchor(.button)
        .padding(.trailing, ChapterTOCCurrentChapterPill.trailingInset)
        .padding(.bottom, ChapterTOCCurrentChapterPill.bottomInset)
    }

    private func button(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: Self.buttonSize, height: Self.buttonSize)
                .background {
                    FloatingGlassBackground(isDark: isDark, outline: tint, shape: AnyShape(Circle()))
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
