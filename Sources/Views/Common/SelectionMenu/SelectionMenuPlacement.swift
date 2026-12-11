import CoreGraphics

/// Chỗ đặt bong bóng hành động khi bôi đen (tâm cho `.position(...)`), dùng chung cho Reader (`FloatingSelectionMenu`) và
/// màn đọc diễn đàn / tin tức (`ForumNewsSelectionMenu`, 1.3.1286).
///
/// - Ngang: giữa màn, kẹp trong lề `margin`; bong bóng rộng hơn cả màn (máy rất nhỏ) ⇒ về giữa thay vì trả số âm.
/// - Dọc: ưu tiên **trên** vùng bôi đen (cách `gap`), không đủ chỗ ⇒ **dưới**, vẫn không đủ ⇒ kẹp trong màn.
///
/// `menuWidth` / `menuHeight` phải là kích thước **thật** của bong bóng (suy ra từ hằng thành phần, không ghi số trần): hai
/// số lệch nhau là bong bóng tràn khỏi mép màn.
enum SelectionMenuPlacement {
    static let gap: CGFloat = 24
    static let margin: CGFloat = 16

    static func centerX(menuWidth: CGFloat, screenWidth: CGFloat) -> CGFloat {
        let half = menuWidth / 2
        let lower = half + margin
        let upper = screenWidth - half - margin
        guard upper > lower else { return screenWidth / 2 }
        return min(max(screenWidth / 2, lower), upper)
    }

    /// `selectionMinY` / `selectionMaxY` theo toạ độ màn (global); `geometryOriginY` = mép trên vùng vẽ bong bóng (global).
    static func centerY(
        menuHeight: CGFloat,
        selectionMinY: CGFloat,
        selectionMaxY: CGFloat,
        geometryOriginY: CGFloat,
        screenHeight: CGFloat
    ) -> CGFloat {
        let localMinY = selectionMinY - geometryOriginY
        let localMaxY = selectionMaxY - geometryOriginY
        let topLimit = margin + menuHeight / 2
        let bottomLimit = screenHeight - margin - menuHeight / 2

        let aboveY = localMinY - gap - menuHeight / 2
        let belowY = localMaxY + gap + menuHeight / 2

        if aboveY >= topLimit {
            return aboveY
        } else if belowY <= bottomLimit {
            return belowY
        } else {
            return min(max(aboveY, topLimit), bottomLimit)
        }
    }
}
