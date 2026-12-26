import SwiftUI

/// Gốc của `AppLockWindow`. Cửa sổ trên cùng quyết định hướng xoay ⇒ trả đúng hướng của màn đang mở bên dưới, kẻo che màn
/// lúc xem phim ngang là phim bị xoay dọc.
final class AppLockHostingController: UIHostingController<AppLockScreen> {
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        let main = view.window?.windowScene?.windows.first {
            !($0 is AppOverlayWindow) && $0.windowLevel == .normal && !$0.isHidden
        }
        guard var top = main?.rootViewController else { return super.supportedInterfaceOrientations }
        while let presented = top.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top.supportedInterfaceOrientations
    }
}
