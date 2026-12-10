import SwiftUI

/// Thanh dưới cố định của màn chủ đề (mockup F3): ‹ Trang trước · ☰ (sheet danh sách trang) · Trang sau ›. Nút hết trang
/// mờ đi (không ẩn — luật "thành phần cố định"). Màu theo nền đọc.
struct ForumThreadBottomBar: View {
    let session: ForumThreadSession
    let theme: ReaderTheme
    let onOpenPageList: () -> Void

    static let height: CGFloat = 52

    var body: some View {
        HStack(spacing: 0) {
            Button(action: session.previous) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.backward")
                    Text("Trang trước")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .disabled(!session.hasPrevious)
            .opacity(session.hasPrevious ? 1 : 0.35)

            Button(action: onOpenPageList) {
                Image(systemName: "list.bullet")
                    .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                    .frame(width: 56, height: Self.height)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Danh sách trang")

            Button(action: session.next) {
                HStack(spacing: 4) {
                    Text("Trang sau")
                    Image(systemName: "chevron.forward")
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .contentShape(Rectangle())
            }
            .disabled(!session.hasNext)
            .opacity(session.hasNext ? 1 : 0.35)
        }
        .font(.system(size: 15, weight: .semibold))
        .buttonStyle(.plain)
        .foregroundStyle(theme.textColor)
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .frame(height: Self.height)
        .background(theme.backgroundColor.opacity(0.96).ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle().fill(theme.textColor.opacity(0.12)).frame(height: 0.5)
        }
    }
}
