import SwiftUI

/// Nút lọc loại của Kệ sách + Lịch sử trên header, giữa 🔍 và "…" (1.3.1311, anh Bửu duyệt mockup
/// https://claude.ai/artifact/UnujFWxQJqWoxesaPnLM2J — "Đổi chip tất cả/truyện chữ/truyện tranh/... ở kệ sách thu vào nút
/// lọc"). Thay hàng chip `ExtensionKindFilterBar` từng nằm dưới hàng tab: hàng tab không còn chỗ cho nút thứ sáu (3 nút
/// tròn + 2 viên chữ đã gần đủ bề ngang máy 393pt).
///
/// Menu hệ thống: "Tất cả" + các loại đang có trên kệ ∪ lịch sử (`ShelfKindFilter.menuKinds`), mỗi dòng có số mục của
/// trang đang xem làm dòng phụ và icon loại; loại đang chọn có ✓ (`Picker` trong `Menu`). Chọn **một** loại như chip cũ.
/// Đang lọc ⇒ icon tô đặc. Icon 17pt nửa đậm, khung `HeaderButtonMetrics.pairIconWidth` như 🔍 đứng cạnh.
struct ShelfKindFilterMenuButton: View {
    @Binding var selection: String
    let filter: ShelfKindFilter
    /// Trang Lịch sử đang hiện ⇒ đếm lịch sử, còn lại đếm kệ.
    let countsHistory: Bool

    private static let allSymbol = "square.grid.2x2"

    var body: some View {
        Menu {
            Picker("Lọc loại", selection: pickerSelection) {
                row(title: "Tất cả", symbol: Self.allSymbol, count: filter.count(of: nil, inHistory: countsHistory), noun: "mục")
                    .tag("")
                ForEach(filter.menuKinds, id: \.self) { kind in
                    row(
                        title: kind.label,
                        symbol: kind.symbolName,
                        count: filter.count(of: kind, inHistory: countsHistory),
                        noun: kind.shelfItemNoun
                    )
                    .tag(kind.rawValue)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: filter.selectedKind == nil
                ? "line.3.horizontal.decrease.circle"
                : "line.3.horizontal.decrease.circle.fill")
                .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                .frame(width: HeaderButtonMetrics.pairIconWidth, height: HeaderMetrics.iconFrameHeight)
        }
        .accessibilityLabel("Lọc loại: \(filter.selectedKind?.label ?? "Tất cả")")
    }

    /// Đọc loại **đang áp** (lựa chọn đã lưu bị bỏ qua thì là "Tất cả") để ✓ luôn khớp danh sách; ghi thẳng vào
    /// `@AppStorage` của Kệ.
    private var pickerSelection: Binding<String> {
        Binding(
            get: { filter.selectedKind?.rawValue ?? "" },
            set: { value in
                AppLogger.shared.log("📚 [Shelf] Lọc loại: \(value.isEmpty ? "Tất cả" : value)")
                selection = value
            }
        )
    }

    /// Dòng menu: tên + dòng phụ "N truyện / video / chủ đề…" + icon loại.
    private func row(title: String, symbol: String, count: Int, noun: String) -> some View {
        Label {
            Text(title)
            Text("\(count) \(noun)")
        } icon: {
            Image(systemName: symbol)
        }
    }
}
