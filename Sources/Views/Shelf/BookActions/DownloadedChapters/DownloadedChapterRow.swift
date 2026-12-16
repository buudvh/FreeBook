import SwiftUI

/// Một hàng của màn "Chương đã tải": [ô tròn khi đang chọn] tên chương (2 dòng) + dung lượng, 🗑 bên phải (ngoài chế độ
/// chọn). Vuốt trái = xoá. Không bọc cả hàng trong `Button` (trong `List` mọi nút của hàng cùng kích hoạt) — vùng chữ nhận
/// chạm / nhấn giữ, 🗑 là nút riêng `.borderless`.
struct DownloadedChapterRow: View {
    let item: DownloadedChapterListing.Item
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
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.body)
                        .foregroundColor(palette.text)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(DownloadedChapterListing.formattedSize(item.bytes))
                        .font(.caption)
                        .foregroundColor(palette.secondaryText)
                }
                Spacer(minLength: 4)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .onLongPressGesture(minimumDuration: BookSheetAction.longPressMinimumDuration, perform: onLongPress)

            if !isSelecting {
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.red)
                        .frame(width: 36, height: 36, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Xoá bản tải chương này")
            }
        }
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(palette.divider)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            if !isSelecting {
                Button(role: .destructive, action: onDelete) {
                    Label("Xoá", systemImage: "trash")
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAction(named: "Xoá bản tải", onDelete)
    }
}
