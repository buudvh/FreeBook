import ObjectiveC
import UIKit

/// Delegate **trung gian** đặt lên `presentationController` của một sheet SwiftUI để báo lượt **người dùng tự đóng** sheet
/// (`presentationControllerDidDismiss` — UIKit chỉ gọi cho vuốt xuống / chạm ra ngoài, không cho `dismiss` bằng code).
/// SwiftUI không có API nào báo riêng sự kiện này. Từ 1.3.1214 không chặn lượt đóng nào nữa (1.3.1066–1.3.1213 chặn bằng
/// `presentationControllerShouldDismiss` để hỏi "Bỏ thay đổi?").
///
/// Bất biến quan trọng nhất: **mọi** callback của delegate gốc (của SwiftUI) phải tới được nó. SwiftUI đưa binding
/// `isPresented`/`item` của `.sheet` về `false` trong `presentationControllerDidDismiss`; nuốt mất callback đó là sheet
/// kẹt "đang mở" và không mở lại được nữa. Vì vậy:
/// - bốn callback vòng đời được cài tường minh và luôn gọi tiếp bản gốc;
/// - mọi selector khác chuyển thẳng sang bản gốc (`responds(to:)` + `forwardingTarget(for:)`).
///
/// Một proxy cho một presentation controller (giữ bằng associated object); chủ handler (`owner`) gỡ đúng phần của mình.
@MainActor
final class SheetDismissDelegateProxy: NSObject, UISheetPresentationControllerDelegate {
    private static let associationKey = UnsafeRawPointer(UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1))

    nonisolated(unsafe) var original: UIAdaptivePresentationControllerDelegate?

    private weak var host: UIPresentationController?
    private var dismissHandler: (() -> Void)?
    private var handlerOwner: ObjectIdentifier?

    static func install(on presentationController: UIPresentationController) -> SheetDismissDelegateProxy {
        let proxy: SheetDismissDelegateProxy
        if let existing = objc_getAssociatedObject(presentationController, associationKey) as? SheetDismissDelegateProxy {
            proxy = existing
        } else {
            proxy = SheetDismissDelegateProxy()
            objc_setAssociatedObject(presentationController, associationKey, proxy, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
        if presentationController.delegate !== proxy {
            proxy.original = presentationController.delegate
            presentationController.delegate = proxy
        }
        proxy.host = presentationController
        return proxy
    }

    func setHandler(owner: AnyObject, onUserDismiss: @escaping () -> Void) {
        handlerOwner = ObjectIdentifier(owner)
        dismissHandler = onUserDismiss
    }

    func uninstall(owner: AnyObject) {
        guard handlerOwner == ObjectIdentifier(owner) else { return }
        handlerOwner = nil
        dismissHandler = nil
        if let host {
            if host.delegate === self {
                host.delegate = original
            }
            objc_setAssociatedObject(host, Self.associationKey, nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
        host = nil
        original = nil
    }

    // MARK: - Callback vòng đời (luôn gọi tiếp bản gốc)

    func presentationControllerShouldDismiss(_ presentationController: UIPresentationController) -> Bool {
        original?.presentationControllerShouldDismiss?(presentationController) ?? true
    }

    func presentationControllerWillDismiss(_ presentationController: UIPresentationController) {
        original?.presentationControllerWillDismiss?(presentationController)
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        original?.presentationControllerDidDismiss?(presentationController)
        dismissHandler?()
    }

    func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
        original?.presentationControllerDidAttemptToDismiss?(presentationController)
    }

    // MARK: - Chuyển tiếp mọi selector còn lại

    nonisolated override func responds(to aSelector: Selector!) -> Bool {
        if super.responds(to: aSelector) { return true }
        return original?.responds(to: aSelector) ?? false
    }

    nonisolated override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if let original, original.responds(to: aSelector) { return original }
        return super.forwardingTarget(for: aSelector)
    }
}
