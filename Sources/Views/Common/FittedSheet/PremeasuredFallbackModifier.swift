import SwiftUI

/// Phần kiểu sheet chỉ dành cho đường lùi `.sheet` (xem các hàm `premeasuredFallback…`).
struct PremeasuredFallbackModifier: ViewModifier {
    enum Role {
        case chrome
        case fitted(String)
        case largePage
    }

    let role: Role
    @Environment(\.premeasuredSheetActions) private var sheet

    @ViewBuilder
    func body(content: Content) -> some View {
        if sheet.isPremeasured {
            content
        } else {
            switch role {
            case .chrome:
                content
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(16)
                    .presentationBackground { DrawerGlassSheetBackground() }
            case .fitted(let key):
                content.fittedSheet(key, allowsLarge: false, measuring: .content)
            case .largePage:
                content.presentationDetents([.large])
            }
        }
    }
}

extension View {
    /// Kiểu sheet kiểu hub cho nội dung mở được **cả hai đường** (sheet "+", "đang đọc chương này"): trong sheet đo trước
    /// ⇒ không gắn gì (nơi trình bày lo nấc, thanh kéo, bo, nền); đường lùi `.sheet` ⇒ thanh kéo + bo 16 + nền kính.
    func premeasuredFallbackChrome() -> some View {
        modifier(PremeasuredFallbackModifier(role: .chrome))
    }

    /// Đường lùi `.sheet` ⇒ `.fittedSheet(key, allowsLarge: false, measuring: .content)`; trong sheet đo trước ⇒ không gì.
    func premeasuredFallbackFitted(_ key: String) -> some View {
        modifier(PremeasuredFallbackModifier(role: .fitted(key)))
    }

    /// Trang lớn trong sheet: đường lùi ⇒ `.presentationDetents([.large])`; sheet đo trước ⇒ nội dung tự gọi
    /// `premeasuredSheetActions.setLarge` (xem `PremeasuredSheetController`).
    func premeasuredFallbackLargePage() -> some View {
        modifier(PremeasuredFallbackModifier(role: .largePage))
    }
}
