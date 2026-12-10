import SwiftUI

/// Header tự dựng của màn đọc diễn đàn / tin tức (mockup F3 / F5, như header Reader): ⌄ đóng · khối tiêu đề (tên chủ đề /
/// bài ở dòng 1, "Trang 3/12" hoặc tên nguồn ở dòng 2 — `HeaderTitleBlock`) · nút dịch của Reader · nút kệ
/// (`AppGlyph.bookPlus` / `.bookCheck`, đang ở kệ tô xanh lá) · ⋯ mở ngăn kéo. Màu theo nền đọc.
struct ForumNewsReaderHeader: View {
    let title: String
    let subtitle: String
    let theme: ReaderTheme
    let bookId: String
    let packageId: String
    let sourceName: String
    let isChineseSourceHint: Bool?
    let isOnShelf: Bool
    let canToggleShelf: Bool
    let onClose: () -> Void
    let onToggleShelf: () -> Void
    let onOpenMenu: () -> Void

    static let height: CGFloat = HeaderMetrics.rowHeight + 4

    var body: some View {
        HStack(spacing: 6) {
            HeaderLeadingIconButton(systemName: "chevron.down", accessibilityLabel: "Đóng", tint: theme.textColor,
                                    action: onClose)
            HeaderTitleBlock(
                title: title,
                subtitle: subtitle.isEmpty ? nil : subtitle,
                titleColor: theme.textColor,
                subtitleColor: theme.textColor.opacity(0.6)
            )
            .padding(.leading, -HeaderLeadingIconButton.titleOverlap)
            .allowsHitTesting(false)
            .frame(maxWidth: .infinity, alignment: .leading)

            ReaderTranslationScopeMenuView(
                bookId: bookId,
                packageId: packageId,
                sourceName: sourceName,
                textColor: theme.textColor,
                showBackground: false,
                isChineseSourceHint: isChineseSourceHint,
                iconSize: HeaderMetrics.assetIconSize,
                frameWidth: HeaderMetrics.iconFrameWidth,
                frameHeight: HeaderMetrics.iconFrameHeight
            )

            Button(action: onToggleShelf) {
                (isOnShelf ? AppGlyph.bookCheck : AppGlyph.bookPlus)
                    .image(size: HeaderMetrics.assetIconSize)
                    .foregroundStyle(isOnShelf ? Color.green : theme.textColor)
                    .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canToggleShelf)
            .opacity(canToggleShelf ? 1 : 0.4)
            .accessibilityLabel(isOnShelf ? "Bỏ khỏi kệ" : "Thêm vào kệ")

            Button(action: onOpenMenu) {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                    .foregroundStyle(theme.textColor)
                    .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Tuỳ chọn")
        }
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .frame(height: Self.height)
        .background(theme.backgroundColor.opacity(0.96).ignoresSafeArea(edges: .top))
    }
}
