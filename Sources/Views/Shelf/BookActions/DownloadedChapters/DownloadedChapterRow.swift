import SwiftUI

/// Một hàng của màn "Chương đã tải": [ô tròn khi đang chọn] tên chương (2 dòng) + dung lượng, 🗑 bên phải (ngoài chế độ
/// chọn). Vuốt trái = xoá. Không bọc cả hàng trong `Button` (trong `List` mọi nút của hàng cùng kích hoạt) — vùng chữ nhận
/// chạm / nhấn giữ, 🗑 là nút riêng `.borderless`.
///
/// Phim ("Tập đã tải", 1.3.1366): dòng phụ "720p · 450 MB"; tập tải dở "Tải dở · 120 MB" (cam); tập đang tải "Đang tải"
/// (màu nhấn) — không có 🗑, không vuốt xoá, không chọn được (ô tròn mờ).
struct DownloadedChapterRow: View {
    let item: DownloadedChapterListing.Item
    /// "chương" / "tập" — nhãn trợ năng của 🗑.
    var noun: String = "chương"
    let palette: ChapterTOCPalette
    let isSelecting: Bool
    let isSelected: Bool
    let onTap: () -> Void
    let onLongPress: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                if isSelecting {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20))
                        .foregroundStyle(isSelected ? Color.accentColor : palette.secondaryText)
                        .opacity(item.isDeletable ? 1 : 0.35)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.body)
                        .foregroundColor(palette.text)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(caption)
                        .font(.caption)
                        .foregroundColor(captionColor)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .onLongPressGesture(minimumDuration: BookSheetAction.longPressMinimumDuration, perform: onLongPress)

            if !isSelecting, item.isDeletable {
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.red)
                        .frame(width: 36, height: 36, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Xoá bản tải \(noun) này")
            }
        }
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(palette.divider)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            if !isSelecting, item.isDeletable {
                Button(role: .destructive, action: onDelete) {
                    Label("Xoá", systemImage: "trash")
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAction(named: "Xoá bản tải", onDelete)
    }

    /// "8,4 MB" / "720p · 450 MB" / "Tải dở · 120 MB" / "Đang tải".
    private var caption: String {
        let size = DownloadedChapterListing.formattedSize(item.bytes)
        switch item.status {
        case .complete: return item.detail.isEmpty ? size : "\(item.detail) · \(size)"
        case .partial: return "Tải dở · \(size)"
        case .downloading: return "Đang tải"
        }
    }

    private var captionColor: Color {
        switch item.status {
        case .complete: return palette.secondaryText
        case .partial: return .orange
        case .downloading: return .accentColor
        }
    }
}
