import SwiftUI
import UIKit

/// Báo khi sheet **trình bày xong** — `viewDidAppear` của một bộ điều khiển con rỗng chạy lúc sheet trượt lên xong (sheet
/// phủ lên đóng lại thì có thể chạy lại — bên nhận tự bỏ qua) — và ghi bộ điều khiển vào `box` để `FittedSheetSizer` hỏi
/// "có sheet con phủ lên không / sheet có đang đóng không". Đổi bộ nấc giữa lúc sheet đang trượt lên có thể làm sheet lồng
/// tự đóng (1.3.1171). Không nhận chạm, không chiếm chỗ. Một đầu dò cho mọi sheet vừa nội dung (1.3.1191).
struct FittedSheetOpeningProbe: UIViewControllerRepresentable {
    let box: FittedSheetSizer.ProbeBox
    let onAppeared: () -> Void

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.onAppeared = onAppeared
        box.controller = controller
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.onAppeared = onAppeared
        box.controller = controller
    }

    final class Controller: UIViewController {
        var onAppeared: (() -> Void)?

        override func viewDidLoad() {
            super.viewDidLoad()
            view.isUserInteractionEnabled = false
            view.backgroundColor = .clear
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            // Ra khỏi lượt của UIKit rồi mới ghi trạng thái SwiftUI.
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated { self?.onAppeared?() }
            }
        }
    }
}
