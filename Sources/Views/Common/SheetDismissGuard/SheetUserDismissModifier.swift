import SwiftUI

/// Gọi `action` khi **người dùng tự đóng** sheet (vuốt xuống / chạm ra ngoài) — không gọi khi màn tự đóng bằng `dismiss`
/// (lưu xong…). Dùng để dọn dữ liệu tạm của bản đang sửa dở (bản nháp của màn Thêm / Sửa rule).
///
/// Thay `confirmDiscardOnSwipe` (1.3.641–1.3.1213: sheet có nội dung chưa lưu thì chặn đóng và hỏi "Bỏ thay đổi?") — 1.3.1214
/// anh Bửu: "bỏ đi việc hỏi lại khi đang sửa lở dở mà đóng". Nay mọi sheet đóng thẳng, bản đang sửa dở mất như đã chọn "Bỏ
/// thay đổi". Đừng dựng lại hộp hỏi.
///
/// Bắt bằng `presentationControllerDidDismiss` của delegate trung gian (`SheetUserDismissProbe` + `SheetDismissDelegateProxy`):
/// UIKit chỉ báo callback này cho lượt đóng do người dùng, đường `dismiss` của SwiftUI / UIKit không báo. Gắn ở **gốc** nội
/// dung sheet.
struct SheetUserDismissModifier: ViewModifier {
    let action: () -> Void

    func body(content: Content) -> some View {
        content
            .background(
                SheetUserDismissProbe(onUserDismiss: action)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            )
    }
}

extension View {
    /// `action` chạy khi người dùng vuốt xuống / chạm ra ngoài để đóng sheet — xem `SheetUserDismissModifier`.
    func onUserDismissSheet(perform action: @escaping () -> Void) -> some View {
        modifier(SheetUserDismissModifier(action: action))
    }
}
