import SwiftUI
import UIKit

/// Mở sheet "Trước đó có gì?" bằng UIKit, dùng chung cho Reader và sheet tuỳ chọn truyện ở Kệ. Không gắn `.sheet` trong
/// Reader: sheet ở đó tự đóng khi Reader vẽ lại (1.3.1445).
@MainActor
enum BookRecapPresenter {
    /// `onOpenChapter`: Reader đang ở dưới tự nhảy chương; `nil` ⇒ nhờ Kệ mở Reader. Chạy khi sheet đã đóng hẳn.
    static func present(_ request: BookRecapRequest, onOpenChapter: ((Int) -> Void)?) {
        Task {
            // Ngăn kéo / sheet vừa bấm có thể còn đang trượt ra.
            for _ in 0..<10 {
                if let top = LegadoPresentationPresenter.topViewController() {
                    top.present(makeController(request, onOpenChapter: onOpenChapter), animated: true)
                    return
                }
                try? await Task.sleep(for: .milliseconds(100))
            }
            AppLogger.shared.log("❌ 🤖 [AIRecap] Không có màn để mở phần tóm tắt")
        }
    }

    private static func makeController(_ request: BookRecapRequest, onOpenChapter: ((Int) -> Void)?) -> UIViewController {
        let hosting = UIHostingController(rootView: AnyView(EmptyView()))
        let close: (Int?) -> Void = { [weak hosting] chapterIndex in
            guard let hosting, !hosting.isBeingDismissed else { return }
            hosting.dismiss(animated: true) {
                guard let chapterIndex else { return }
                if let onOpenChapter { onOpenChapter(chapterIndex) } else { openReader(request.bookId, at: chapterIndex) }
            }
        }
        hosting.rootView = AnyView(
            BookRecapView(request: request, opensReader: onOpenChapter == nil, onClose: close)
                .appAccentTint()
                .appGlassUIKitSheet()
        )
        hosting.view.backgroundColor = .clear
        hosting.modalPresentationStyle = .pageSheet
        hosting.sheetPresentationController?.prefersGrabberVisible = true
        hosting.sheetPresentationController?.preferredCornerRadius = 16
        return hosting
    }

    private static func openReader(_ bookId: String, at chapterIndex: Int) {
        NotificationCenter.default.post(name: .openReaderFromNotification, object: nil, userInfo: [
            FloatingHubWindowManager.bookIdUserInfoKey: bookId,
            FloatingHubWindowManager.chapterIndexUserInfoKey: chapterIndex
        ])
    }
}
