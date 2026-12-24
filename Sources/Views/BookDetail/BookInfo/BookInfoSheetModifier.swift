import SwiftData
import SwiftUI

/// Trình bày popup "Chi tiết sách" (`BookInfoSheet`) dạng sheet kính đo trước. Dùng chung cho Kệ / Tìm trên kệ / Bộ sưu tập,
/// Reader, màn đọc tranh và Chi tiết.
struct BookInfoSheetModifier: ViewModifier {
    @Binding var item: BookInfoSheetRequest?
    @Binding var coversScreen: Bool
    let onDismiss: () -> Void

    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content.glassPremeasuredSheet(item: $item, key: "Chi tiết sách", onDismiss: {
            coversScreen = false
            onDismiss()
        }) { request in
            BookInfoSheet(request: request, coversScreen: $coversScreen)
                .modelContext(modelContext)
        }
    }
}

extension View {
    /// `coversScreen`: `true` trong lúc trình duyệt / popup đổi bìa mở từ sheet đang che cả màn — cover chồng sheet vẫn làm màn
    /// bên dưới `onDisappear`, nên Reader và màn đọc tranh đọc cờ này để không dọn dẹp như lúc thoát.
    func bookInfoSheet(
        item: Binding<BookInfoSheetRequest?>,
        coversScreen: Binding<Bool> = .constant(false),
        onDismiss: @escaping () -> Void = {}
    ) -> some View {
        modifier(BookInfoSheetModifier(item: item, coversScreen: coversScreen, onDismiss: onDismiss))
    }
}
