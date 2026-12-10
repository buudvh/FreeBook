import SwiftData
import SwiftUI
import UIKit

/// Trình bày màn đọc chủ đề / bài báo từ một item danh sách (`ContentDetailRouter`, như `AudioPlayerPresenter`): UIKit
/// `.fullScreen` trên màn trên cùng ⇒ mọi lối mở item (Khám phá, Thể loại, Tìm một nguồn, Đề xuất…) không phải sửa từng chỗ
/// gọi. Trình bày bằng UIKit ⇒ gắn lại màu nhấn + `modelContainer`. Mở từ Kệ / Lịch sử thì đi `BookContentDestination`.
@MainActor
enum ForumNewsReaderPresenter {
    private static let maxRetryCount = 6

    static func present(_ request: ForumNewsReaderRequest, modelContainer: ModelContainer, retryCount: Int = 0) {
        guard let top = VideoPlayerPresenter.findTopViewController() else {
            AppLogger.shared.log("❌ [ForumNews] Không tìm được màn để trình bày màn đọc")
            return
        }
        if top.isBeingPresented || top.isBeingDismissed {
            guard retryCount < maxRetryCount else {
                AppLogger.shared.log("❌ [ForumNews] Trình bày màn đọc thất bại: màn trên cùng đang chuyển cảnh quá lâu")
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                MainActor.assumeIsolated { present(request, modelContainer: modelContainer, retryCount: retryCount + 1) }
            }
            return
        }
        let host = UIHostingController(rootView: AnyView(EmptyView()))
        host.modalPresentationStyle = .fullScreen
        host.rootView = AnyView(
            ForumNewsReaderScreen(request: request, onClose: { [weak host] in
                (host?.presentingViewController ?? host)?.dismiss(animated: true)
            })
            .appAccentTint()
            .modelContainer(modelContainer)
        )
        AppLogger.shared.log("📰 [ForumNews] Mở \(request.kind == .forum ? "chủ đề" : "bài báo") từ danh sách (tiện ích=\(request.packageId))")
        top.present(host, animated: true)
    }
}
