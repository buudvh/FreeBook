import SwiftData
import SwiftUI
import UIKit

/// Trình duyệt trong app cho link gửi vào mà không tiện ích nào khớp. Trình bày bằng UIKit để chồng được lên mọi màn;
/// `.overFullScreen` giữ màn bên dưới (Reader…) không chạy dọn dẹp như khi bị đóng.
///
/// Nút "Nhập" của trình duyệt gọi `onImport` rồi mới đóng ⇒ mở truyện sau khi trình duyệt đã rời màn (cùng lý do với
/// `ImportBrowserCoverModifier`).
final class IncomingShareBrowserController: UIHostingController<AnyView> {
    typealias ImportHandler = (_ detailUrl: String, _ packageId: String, _ sourceName: String) -> Void

    private var pendingImport: (() -> Void)?

    init(link: String, modelContainer: ModelContainer, onImport: @escaping ImportHandler) {
        super.init(rootView: AnyView(EmptyView()))
        modalPresentationStyle = .overFullScreen
        modalPresentationCapturesStatusBarAppearance = true
        rootView = AnyView(
            BypassWebView(urlString: link, onImport: { [weak self] detailUrl, packageId, sourceName in
                self?.pendingImport = { onImport(detailUrl, packageId, sourceName) }
            })
            .appAccentTint()
            .modelContainer(modelContainer)
        )
    }

    @available(*, unavailable)
    required dynamic init?(coder aDecoder: NSCoder) {
        fatalError("Không dựng từ storyboard")
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard isBeingDismissed, let action = pendingImport else { return }
        pendingImport = nil
        DispatchQueue.main.async(execute: action)
    }
}
