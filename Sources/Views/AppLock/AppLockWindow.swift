import UIKit

/// Cửa sổ màn khoá: trên mọi cửa sổ của app kể cả toast (`.alert`), nhận hết chạm khi đang hiện.
final class AppLockWindow: UIWindow, AppOverlayWindow {
    static let level = UIWindow.Level(rawValue: UIWindow.Level.alert.rawValue + 10)

    /// VoiceOver cũng không đọc được nội dung phía sau.
    override var accessibilityViewIsModal: Bool {
        get { true }
        set {}
    }
}
