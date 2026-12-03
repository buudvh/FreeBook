import SwiftUI
import UIKit

/// View controller vô hình gắn vào nội dung sheet để tìm `presentationController` của **chính** sheet đó và đặt
/// `SheetDismissDelegateProxy` lên nó — proxy báo `onUserDismiss` khi người dùng tự đóng sheet (1.3.1214; trước là probe
/// chặn đóng để hỏi "Bỏ thay đổi?").
///
/// Tìm theo chuỗi `parent` từ chính probe lên gốc (view controller được trình bày), **không** lấy "view controller
/// đang trình bày trên cùng": màn có sheet con sẽ ra nhầm presentation controller. Cài lại ở mỗi `updateUIViewController`
/// vì SwiftUI có thể gán lại delegate của nó giữa chừng.
struct SheetUserDismissProbe: UIViewControllerRepresentable {
    let onUserDismiss: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIViewController(context: Context) -> ProbeViewController {
        let controller = ProbeViewController()
        let coordinator = context.coordinator
        controller.onDidAppear = { [weak coordinator] probe in
            coordinator?.install(from: probe, logsFailure: true)
        }
        return controller
    }

    func updateUIViewController(_ controller: ProbeViewController, context: Context) {
        context.coordinator.onUserDismiss = onUserDismiss
        // Lượt update đầu có thể chạy trước khi probe vào cây view controller ⇒ chưa tìm được, không log.
        context.coordinator.install(from: controller, logsFailure: false)
    }

    static func dismantleUIViewController(_ controller: ProbeViewController, coordinator: Coordinator) {
        coordinator.detach()
    }

    @MainActor
    final class Coordinator {
        var onUserDismiss: () -> Void = {}
        private weak var proxy: SheetDismissDelegateProxy?
        private var didLogMissing = false

        func install(from controller: UIViewController, logsFailure: Bool) {
            guard let presentationController = Self.presentationController(of: controller) else {
                if logsFailure && !didLogMissing {
                    didLogMissing = true
                    AppLogger.shared.log("❌ [SheetUserDismiss] Không tìm thấy presentationController của sheet — đóng sheet sẽ không dọn bản nháp")
                }
                return
            }
            let proxy = SheetDismissDelegateProxy.install(on: presentationController)
            proxy.setHandler(owner: self) { [weak self] in self?.onUserDismiss() }
            self.proxy = proxy
        }

        func detach() {
            proxy?.uninstall(owner: self)
            proxy = nil
        }

        private static func presentationController(of controller: UIViewController) -> UIPresentationController? {
            var root = controller
            if root.parent == nil, let enclosing = enclosingViewController(of: controller.view) {
                root = enclosing
            }
            while let parent = root.parent {
                root = parent
            }
            guard root.presentingViewController != nil else { return nil }
            return root.presentationController
        }

        private static func enclosingViewController(of view: UIView) -> UIViewController? {
            var responder: UIResponder? = view.superview
            while let current = responder {
                if let viewController = current as? UIViewController { return viewController }
                responder = current.next
            }
            return nil
        }
    }

    final class ProbeViewController: UIViewController {
        var onDidAppear: ((UIViewController) -> Void)?

        override func viewDidLoad() {
            super.viewDidLoad()
            view.isUserInteractionEnabled = false
            view.backgroundColor = .clear
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            onDidAppear?(self)
        }
    }
}
