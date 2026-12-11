import SwiftUI

/// Bong bóng hành động khi bôi đen trong bài diễn đàn / bài báo (1.3.1286, anh Bửu duyệt mockup qua /restate: "thêm các
/// option bôi đen của reader cho tin tức/diễn đàn. Trừ ghi chú và dấu trang/phiên âm", "tái cấu trúc thành 1 hàng"; màn
/// chưa có TTS / lọc rác nên anh bỏ cả Nghe, Thay thế, Xoá) — **một hàng** Copy · Dịch · Tìm, cùng ô / nền / chỗ đặt với
/// bong bóng hai hàng của Reader (`SelectionMenuItemLabel`, `.selectionMenuBubble()`, `SelectionMenuPlacement`).
///
/// Có vùng chọn ⇒ lớp trong suốt phủ màn bắt chạm ra ngoài để bỏ bôi đen, như `ReaderFloatingMenuOverlayView`. Bấm một ô
/// ⇒ chụp vùng chọn, bỏ bôi đen rồi mới chạy việc. Chỉ view này đọc `controller.selection`.
struct ForumNewsSelectionMenu: View {
    typealias Selection = RichTextSelectionController.Selection

    let controller: RichTextSelectionController
    let onCopy: (Selection) -> Void
    let onTranslate: (Selection) -> Void
    let onSearch: (Selection) -> Void

    private static let buttonWidth: CGFloat = 52
    private static let menuHeight: CGFloat = 46
    private static let horizontalPadding: CGFloat = 2
    private static let itemCount: CGFloat = 3
    /// Suy ra từ hằng thành phần — vừa là bề rộng thật vừa là số kẹp toạ độ `x` (`SelectionMenuPlacement`).
    private static var menuWidth: CGFloat { buttonWidth * itemCount + horizontalPadding * 2 }

    var body: some View {
        let selection = controller.selection
        GeometryReader { geometry in
            if let selection {
                ZStack {
                    Color.clear
                        .contentShape(Rectangle())
                        .simultaneousGesture(TapGesture().onEnded { controller.clear() })
                    bubble(selection)
                        .position(
                            x: SelectionMenuPlacement.centerX(menuWidth: Self.menuWidth, screenWidth: geometry.size.width),
                            y: SelectionMenuPlacement.centerY(
                                menuHeight: Self.menuHeight,
                                selectionMinY: selection.minY,
                                selectionMaxY: selection.maxY,
                                geometryOriginY: geometry.frame(in: .global).minY,
                                screenHeight: geometry.size.height
                            )
                        )
                }
            }
        }
        .allowsHitTesting(selection != nil)
    }

    private func bubble(_ selection: Selection) -> some View {
        HStack(spacing: 0) {
            cell(SelectionMenuItemLabel(glyph: .copy, label: "Copy")) { onCopy(selection) }
            cell(SelectionMenuItemLabel(systemImage: "character.book.closed.fill", label: "Dịch")) { onTranslate(selection) }
            cell(SelectionMenuItemLabel(systemImage: "magnifyingglass", label: "Tìm")) { onSearch(selection) }
        }
        .padding(.horizontal, Self.horizontalPadding)
        .selectionMenuBubble()
        .fixedSize()
    }

    private func cell(_ label: SelectionMenuItemLabel<AnyView>, action: @escaping () -> Void) -> some View {
        Button {
            controller.clear()
            action()
        } label: {
            label
        }
        .frame(width: Self.buttonWidth, height: Self.menuHeight)
    }
}
