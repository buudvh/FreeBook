import SwiftUI
import UIKit

/// Báo khi sheet **trình bày xong** — `viewDidAppear` của một bộ điều khiển con rỗng chạy lúc sheet trượt lên xong (sheet
/// phủ lên đóng lại thì có thể chạy lại — bên nhận tự bỏ qua). Dùng cho `FittedScrollSheetModifier`: đổi bộ nấc giữa lúc
/// sheet đang trượt lên có thể làm sheet lồng tự đóng (1.3.1171 — cùng cách với `DictEntryEditSheet.OpeningProbe`).
/// Không nhận chạm, không chiếm chỗ.
struct FittedSheetOpeningProbe: UIViewControllerRepresentable {
    let onAppeared: () -> Void

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.onAppeared = onAppeared
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.onAppeared = onAppeared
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
