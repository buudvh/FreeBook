import SwiftUI

/// **Sheet kính trang lớn trình bày bằng UIKit** cho nội dung `NavigationStack` / `Form` / `List` (không có chiều cao tự nhiên ⇒
/// mở thẳng nấc `.large`, không đo). Dùng thay `.sheet { … }.appGlassSheet()` khi sheet đó **còn mở tiếp sheet khác**: nó là
/// `UIHostingController` riêng nên màn bên dưới vẽ lại không dựng lại cây của nó, cờ của sheet con không mất (1.3.1445, 1.3.1452).
///
/// Chỗ gắn phải là **gốc** màn, không phải hàng của `Form` / `List`: chỗ gắn bị gỡ thì sheet đóng theo. Không thừa hưởng
/// environment ⇒ `modelContainer` gắn sẵn ở đây, giá trị khác nơi gọi tự truyền.
struct GlassLargePremeasuredSheet<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        if let container = DownloadManager.shared.container {
            content.modifier(GlassPremeasuredSheetChrome()).modelContainer(container)
        } else {
            content.modifier(GlassPremeasuredSheetChrome())
        }
    }
}

extension View {
    func glassLargePremeasuredSheet<Item: Identifiable, Sheet: View>(
        item: Binding<Item?>,
        key: String,
        onDismiss: @escaping () -> Void = {},
        @ViewBuilder content: @escaping (Item) -> Sheet
    ) -> some View {
        premeasuredSheet(
            item: item,
            key: { _ in key },
            startsLarge: true,
            onDismiss: onDismiss,
            background: { DrawerGlassSheetBackground() },
            content: { value in GlassLargePremeasuredSheet { content(value) } }
        )
    }

    func glassLargePremeasuredSheet<Sheet: View>(
        isPresented: Binding<Bool>,
        key: String,
        onDismiss: @escaping () -> Void = {},
        @ViewBuilder content: @escaping () -> Sheet
    ) -> some View {
        premeasuredSheet(
            isPresented: isPresented,
            key: key,
            startsLarge: true,
            onDismiss: onDismiss,
            background: { DrawerGlassSheetBackground() },
            content: { GlassLargePremeasuredSheet { content() } }
        )
    }
}
