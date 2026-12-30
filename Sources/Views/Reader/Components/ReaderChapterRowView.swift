import SwiftUI

/// Một hàng của danh sách chương.
///
/// Từ 1.3.334 hàng **không** còn là một `Button` bọc cả dòng: nút tải từng chương phải là vùng chạm
/// riêng, bọc chung một `Button` thì bấm nút tải sẽ nhảy luôn sang chương đó. Vì vậy vùng chọn chương
/// là `HStack` con có `contentShape` + `onTapGesture`, còn phụ kiện bên phải đứng ngoài vùng đó.
public struct ReaderChapterRowView: View {
    public let chapter: ReaderChapterRowState
    public let isCurrent: Bool
    public let isRead: Bool
    public let displayTitle: String
    public let theme: ReaderTheme
    public let isDownloading: Bool
    /// Số thứ tự của chương trong mục lục; `nil` = không có số (vẫn giữ chỗ cột).
    public let ordinal: Int?
    /// Bề rộng cột số (chữ số của số lớn nhất); `0` = công tắc "Hiện số thứ tự chương" tắt ⇒ không có cột.
    public let ordinalDigits: Int
    public let onSelect: () -> Void
    /// `nil` = truyện này không tải lẻ được (TXT nội bộ, hoặc chưa có trong kệ) ⇒ không hiện nút.
    public let onDownload: (() -> Void)?
    /// Dấu trang / số ghi chú của chương (tab Mục lục, 1.3.1040) — icon nhỏ trước phụ kiện tải.
    public let isBookmarked: Bool
    public let noteCount: Int

    public init(
        chapter: ReaderChapterRowState,
        isCurrent: Bool,
        isRead: Bool = false,
        displayTitle: String,
        theme: ReaderTheme,
        isDownloading: Bool = false,
        ordinal: Int? = nil,
        ordinalDigits: Int = 0,
        onSelect: @escaping () -> Void,
        onDownload: (() -> Void)? = nil,
        isBookmarked: Bool = false,
        noteCount: Int = 0
    ) {
        self.chapter = chapter
        self.isCurrent = isCurrent
        self.isRead = isRead
        self.displayTitle = displayTitle
        self.theme = theme
        self.isDownloading = isDownloading
        self.ordinal = ordinal
        self.ordinalDigits = ordinalDigits
        self.onSelect = onSelect
        self.onDownload = onDownload
        self.isBookmarked = isBookmarked
        self.noteCount = noteCount
    }

    public var body: some View {
        if chapter.isPlaceholder {
            placeholderRow
        } else {
            contentRow
        }
    }

    /// Hàng nằm trong panel Mục lục (`ChapterTOCPanelBackground`) ⇒ màu theo bảng màu của panel, nền trong suốt.
    private var palette: ChapterTOCPalette { .reader(theme) }

    private var contentRow: some View {
        HStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                ordinalColumn
                Text(displayTitle)
                    .font(ChapterOrdinalLabel.compactRowFont)
                    // Đang đọc: chữ trắng chỉ ở nền Tối — nền Sáng/Trầm ấm dùng màu chữ của nền (trắng không đọc được).
                    .foregroundColor(isCurrent ? palette.title : (isRead ? theme.textColor.opacity(0.4) : theme.textColor))
                    .fontWeight(isCurrent ? .semibold : .regular)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onSelect)

            annotationBadges

            ChapterAccessIcon(access: chapter.access, secondaryColor: palette.secondaryText)

            trailingAccessory
                .frame(width: 30, height: 30)
        }
        .padding(.vertical, 4)
        .listRowBackground(isCurrent ? palette.currentRowFill : Color.clear)
        .listRowSeparatorTint(palette.divider)
    }

    @ViewBuilder
    private var annotationBadges: some View {
        if isBookmarked {
            Image(systemName: "bookmark.fill")
                .font(.caption)
                .foregroundColor(.accentColor)
                .accessibilityLabel("Có dấu trang")
        }
        if noteCount > 0 {
            HStack(spacing: 2) {
                Image(systemName: "note.text")
                Text("\(noteCount)")
            }
            .font(.caption)
            .foregroundColor(isCurrent ? .accentColor : theme.textColor.opacity(0.55))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(noteCount) ghi chú")
        }
    }

    /// Ba trạng thái dùng **cùng một** khung 30×30 để hàng không nhảy chiều cao khi đổi trạng thái.
    @ViewBuilder
    private var trailingAccessory: some View {
        if chapter.isCached {
            Image(systemName: "arrow.down.circle.fill")
                .font(.caption)
                .foregroundColor(.green)
                .accessibilityLabel("Chương đã tải")
        } else if isDownloading {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(theme.textColor.opacity(0.7))
                .scaleEffect(0.7)
                .accessibilityLabel("Đang tải chương")
        } else if let onDownload {
            Button(action: onDownload) {
                Image(systemName: "arrow.down.circle")
                    .font(.body)
                    .foregroundColor(theme.textColor.opacity(0.55))
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Tải chương này")
        }
    }

    /// Cột số kiểu flex trước tên (`ChapterOrdinalLabel`); hàng giữ chỗ cũng có để tên không nhảy ngang khi trang nạp xong.
    @ViewBuilder
    private var ordinalColumn: some View {
        if ordinalDigits > 0 {
            ChapterOrdinalLabel(
                ordinal: ordinal,
                digits: ordinalDigits,
                palette: palette,
                isCurrent: isCurrent,
                isRead: isRead,
                font: ChapterOrdinalLabel.compactRowFont
            )
                .padding(.trailing, 8)
        }
    }

    private var placeholderRow: some View {
        HStack(spacing: 0) {
            ordinalColumn
            SkeletonView(width: placeholderWidth, height: 14, color: theme.textColor.opacity(0.18))
            Spacer(minLength: 8)
            SkeletonView(width: 14, height: 14, color: theme.textColor.opacity(0.18))
        }
        .padding(.vertical, 4)
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(palette.divider)
        .accessibilityLabel("Đang tải chương...")
    }

    private var placeholderWidth: CGFloat {
        let widths: [CGFloat] = [150, 130, 160, 120, 140, 110]
        return widths[chapter.index % widths.count]
    }
}
