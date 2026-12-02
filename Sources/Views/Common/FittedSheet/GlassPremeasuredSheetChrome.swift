import SwiftUI

/// **Sheet kính đo trước mở từ màn thường** (đợt 2 của kế hoạch "hết giật sheet", 1.3.1196 — anh Bửu: "tiếp tục fix giật
/// sheet"): `.glassPremeasuredSheet(item:key:…)` / `.glassPremeasuredSheet(isPresented:key:…)` thay cho
/// `.sheet { … }.appGlassSheet()`. Đi qua `.premeasuredSheet` (`PremeasuredSheetAnchor`): dựng nội dung, **đo trước** rồi mới
/// trình bày ⇒ trượt lên đúng chiều cao ngay lần đầu, kể cả khi danh sách dài / ngắn khác lần trước (bộ sưu tập, playlist…).
///
/// Nội dung phải có **chiều cao tự nhiên**: `VStack` các ô (`GlassSheetTitleBar`, `GlassSheetSection`, `.glassSheetCell()`),
/// **không** `NavigationStack` / `Form` / `List` (chúng chiếm hết khung, không đo được). Nội dung luôn nằm trong một
/// `ScrollView` (`alwaysScrolls`, 1.3.1197): cao hơn khung (màn nhỏ, bàn phím) thì cuộn, và cấu trúc không đổi nên ô nhập
/// không mất focus khi bàn phím hiện. Sheet là `UIHostingController` riêng ⇒ **không thừa hưởng environment** của chỗ gắn:
/// kiểu kính (`GlassPremeasuredSheetChrome` — nền ô ẩn, `isGlassSheet`, màu nhấn, tông tối) gắn sẵn ở đây; `modelContext` thì
/// chỗ gắn tự truyền (`.modelContext(...)`) cho sheet có `@Query` hoặc ghi SwiftData. Đóng từ trong sheet: `premeasuredSheetActions.dismiss()` (giữ
/// `dismiss()` của SwiftUI cho đường `.sheet` khi `isPremeasured == false`).
struct GlassPremeasuredSheetChrome: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .environment(\.isGlassSheet, true)
            .appAccentTint()
            .preferredColorScheme(.dark)
    }
}

extension View {
    /// Sheet kính đo trước theo `item` — xem `GlassPremeasuredSheetChrome`. `key`: tên sheet (log `📐 [PreSheet]` + chiều cao
    /// dự phòng khi đo hỏng).
    func glassPremeasuredSheet<Item: Identifiable, Sheet: View>(
        item: Binding<Item?>,
        key: String,
        onDismiss: @escaping () -> Void = {},
        @ViewBuilder content: @escaping (Item) -> Sheet
    ) -> some View {
        premeasuredSheet(
            item: item,
            key: { _ in key },
            alwaysScrolls: true,
            onDismiss: onDismiss,
            background: { DrawerGlassSheetBackground() },
            content: { value in content(value).modifier(GlassPremeasuredSheetChrome()) }
        )
    }

    /// Sheet kính đo trước theo cờ — xem `GlassPremeasuredSheetChrome`.
    func glassPremeasuredSheet<Sheet: View>(
        isPresented: Binding<Bool>,
        key: String,
        onDismiss: @escaping () -> Void = {},
        @ViewBuilder content: @escaping () -> Sheet
    ) -> some View {
        premeasuredSheet(
            isPresented: isPresented,
            key: key,
            alwaysScrolls: true,
            onDismiss: onDismiss,
            background: { DrawerGlassSheetBackground() },
            content: { content().modifier(GlassPremeasuredSheetChrome()) }
        )
    }
}
