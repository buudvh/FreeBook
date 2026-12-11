import SwiftUI

/// Bong bóng hành động khi bôi đen trong Reader: cột "Nghe" cao full bên trái + lưới **2 hàng × 4 cột** — hàng 1 Phiên âm ·
/// Copy · Ghi chú · Dấu trang, hàng 2 Dịch · Thay thế · Tìm · Xoá. 1.3.1212 bỏ ô "Gốc" (sheet Copy gốc) và ô "Đọc" (đọc nhanh
/// chữ bôi đen) theo anh Bửu ⇒ bề rộng 327 → 275pt (1.3.1040–1211 là 2 × 5).
///
/// `menuWidth` phải **suy ra** từ các hằng thành phần, không hard-code: nó vừa là chiều rộng thật của
/// bong bóng vừa là số dùng để kẹp toạ độ `x` trong `.position(...)`. Hai số lệch nhau là menu bị
/// tràn khỏi mép màn hình (bug đã từng có khi lưới còn 3 cột mà hằng số ghi 223).
///
/// Ô (`SelectionMenuItemLabel`), nền bong bóng (`.selectionMenuBubble()`) và chỗ đặt (`SelectionMenuPlacement`) dùng chung
/// với bong bóng một hàng của màn đọc diễn đàn / tin tức (`ForumNewsSelectionMenu`, 1.3.1286).
public struct FloatingSelectionMenu: View {
    public let selectionMinY: CGFloat
    public let selectionMaxY: CGFloat
    public let geometryOriginY: CGFloat
    public let screenWidth: CGFloat
    public let screenHeight: CGFloat
    public let onTranslate: () -> Void
    public let onSpeak: () -> Void
    public let onPhoneme: () -> Void
    public let onCopy: () -> Void
    public let onDeleteJunk: () -> Void
    public let onAddToTTSReplacement: () -> Void
    public let onSearchWeb: () -> Void
    public let onAddNote: () -> Void
    public let onToggleBookmark: () -> Void
    /// Chương của vùng bôi đen đã có dấu trang ⇒ ô hiện "Bỏ dấu".
    public let isChapterBookmarked: Bool

    private let ngheWidth: CGFloat = 62
    private let buttonWidth: CGFloat = 52
    private let columnCount: CGFloat = 4
    private let dividerWidth: CGFloat = 1
    private let horizontalPadding: CGFloat = 2
    private let row1Height: CGFloat = 46
    private let row2Height: CGFloat = 46
    private let menuHeight: CGFloat = 46 + 1 + 46

    private var menuWidth: CGFloat {
        ngheWidth + buttonWidth * columnCount + dividerWidth + horizontalPadding * 2
    }

    public init(
        selectionMinY: CGFloat,
        selectionMaxY: CGFloat,
        geometryOriginY: CGFloat,
        screenWidth: CGFloat,
        screenHeight: CGFloat,
        onTranslate: @escaping () -> Void,
        onSpeak: @escaping () -> Void,
        onPhoneme: @escaping () -> Void,
        onCopy: @escaping () -> Void,
        onDeleteJunk: @escaping () -> Void,
        onAddToTTSReplacement: @escaping () -> Void,
        onSearchWeb: @escaping () -> Void,
        onAddNote: @escaping () -> Void,
        onToggleBookmark: @escaping () -> Void,
        isChapterBookmarked: Bool
    ) {
        self.selectionMinY = selectionMinY
        self.selectionMaxY = selectionMaxY
        self.geometryOriginY = geometryOriginY
        self.screenWidth = screenWidth
        self.screenHeight = screenHeight
        self.onTranslate = onTranslate
        self.onSpeak = onSpeak
        self.onPhoneme = onPhoneme
        self.onCopy = onCopy
        self.onDeleteJunk = onDeleteJunk
        self.onAddToTTSReplacement = onAddToTTSReplacement
        self.onSearchWeb = onSearchWeb
        self.onAddNote = onAddNote
        self.onToggleBookmark = onToggleBookmark
        self.isChapterBookmarked = isChapterBookmarked
    }

    public var body: some View {
        HStack(spacing: 0) {
            // Cột 1: Nghe merge 2 hàng (chiều cao full menu)
            Button(action: onSpeak) {
                SelectionMenuItemLabel(systemImage: "headphones", label: "Nghe")
            }
            .frame(width: ngheWidth, height: menuHeight)

            verticalDivider(height: menuHeight)

            // Cột 2-5: 2 hàng, divider ngang chỉ nằm trong khối này
            VStack(spacing: 0) {
                // Hàng 1: Phiên âm, Copy, Ghi chú, Dấu trang
                HStack(spacing: 0) {
                    Button(action: onPhoneme) {
                        SelectionMenuItemLabel(systemImage: "music.note", label: "Phiên âm")
                    }
                    .frame(width: buttonWidth, height: row1Height)

                    Button(action: onCopy) {
                        SelectionMenuItemLabel(glyph: .copy, label: "Copy")
                    }
                    .frame(width: buttonWidth, height: row1Height)

                    Button(action: onAddNote) {
                        SelectionMenuItemLabel(systemImage: "note.text", label: "Ghi chú")
                    }
                    .frame(width: buttonWidth, height: row1Height)

                    Button(action: onToggleBookmark) {
                        SelectionMenuItemLabel(
                            systemImage: isChapterBookmarked ? "bookmark.slash" : "bookmark",
                            label: isChapterBookmarked ? "Bỏ dấu" : "Dấu trang"
                        )
                    }
                    .frame(width: buttonWidth, height: row1Height)
                }
                .frame(height: row1Height)

                // Divider ngang giữa 2 hàng (không chạy qua cột Nghe)
                Divider()
                    .background(Color.white.opacity(0.15))

                // Hàng 2: Dịch, Thay thế, Rule, Xoá
                HStack(spacing: 0) {
                    Button(action: onTranslate) {
                        SelectionMenuItemLabel(systemImage: "character.book.closed.fill", label: "Dịch")
                    }
                    .frame(width: buttonWidth, height: row2Height)

                    Button(action: onAddToTTSReplacement) {
                        SelectionMenuItemLabel(systemImage: "textformat.alt", label: "Thay thế")
                    }
                    .frame(width: buttonWidth, height: row2Height)

                    Button(action: onSearchWeb) {
                        SelectionMenuItemLabel(systemImage: "magnifyingglass", label: "Tìm")
                    }
                    .frame(width: buttonWidth, height: row2Height)

                    Button(action: onDeleteJunk) {
                        SelectionMenuItemLabel(systemImage: "trash.fill", label: "Xoá")
                            .foregroundColor(.red)
                    }
                    .frame(width: buttonWidth, height: row2Height)
                }
                .frame(height: row2Height)
            }
        }
        .padding(.horizontal, horizontalPadding)
        .selectionMenuBubble()
        .fixedSize()
        .position(x: clampedCenterX, y: clampedCenterY)
    }

    // MARK: - Vị trí

    private var clampedCenterX: CGFloat {
        SelectionMenuPlacement.centerX(menuWidth: menuWidth, screenWidth: screenWidth)
    }

    private var clampedCenterY: CGFloat {
        SelectionMenuPlacement.centerY(
            menuHeight: menuHeight,
            selectionMinY: selectionMinY,
            selectionMaxY: selectionMaxY,
            geometryOriginY: geometryOriginY,
            screenHeight: screenHeight
        )
    }

    private func verticalDivider(height: CGFloat) -> some View {
        Divider()
            .frame(height: height)
            .background(Color.white.opacity(0.15))
    }
}
