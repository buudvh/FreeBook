import SwiftUI

/// Trình duyệt nhập truyện trong `fullScreenCover` — việc của nút "Nhập" chạy **sau khi trình duyệt đã đóng hẳn**
/// (`onDismiss` của cover), không chạy ngay lúc bấm.
///
/// Vì sao (1.3.1298, anh Bửu: "nhập tin tức/diễn đàn từ browser thì không vào xem tin hay topic được (kiểu hiển thị lên
/// rồi out ra)"): `BypassWebView.importBook` gọi `onImport` rồi mới `dismiss()`. Chỗ gọi cũ chạy
/// `ContentDetailRouter.openIfVideo` ngay trong lượt đó — SwiftUI chưa kịp đóng cover nên VC trên cùng vẫn là trình duyệt
/// (chưa `isBeingDismissed`, bộ thử lại của presenter không bắt được) ⇒ màn đọc diễn đàn / tin tức (cũng màn xem phim,
/// màn nghe — trình bày bằng UIKit) chồng lên trình duyệt, rồi cover đóng kéo theo mọi màn chồng trên nó. Chờ cố định
/// 0,3 s là may rủi; `onDismiss` thì chắc.
///
/// Dùng: dựng `BypassWebView` trong closure `browser`, truyền `queueImport` vào `onImport` của nó; `onImport` của
/// modifier chạy sau khi đóng. Đóng trình duyệt mà không nhập ⇒ không làm gì. Log `🌐 [BrowserImport]`.
struct ImportBrowserCoverModifier<Browser: View>: ViewModifier {
    typealias Handler = (_ detailUrl: String, _ extensionPackageId: String, _ sourceName: String) -> Void

    private struct PendingImport {
        let detailUrl: String
        let packageId: String
        let sourceName: String
    }

    @Binding var isPresented: Bool
    let browser: (_ queueImport: @escaping Handler) -> Browser
    let onImport: Handler

    @State private var pending: PendingImport?

    func body(content: Content) -> some View {
        content.fullScreenCover(isPresented: $isPresented, onDismiss: { runPendingImport() }) {
            browser { detailUrl, packageId, sourceName in
                pending = PendingImport(detailUrl: detailUrl, packageId: packageId, sourceName: sourceName)
                AppLogger.shared.log(
                    "🌐 [BrowserImport] Nhập \(URL(string: detailUrl)?.host ?? "?") qua \(packageId) ⇒ chờ trình duyệt đóng"
                )
            }
        }
    }

    private func runPendingImport() {
        guard let pending else { return }
        self.pending = nil
        AppLogger.shared.log("🌐 [BrowserImport] Trình duyệt đã đóng ⇒ mở mục nhập qua \(pending.packageId)")
        onImport(pending.detailUrl, pending.packageId, pending.sourceName)
    }
}

extension View {
    /// `fullScreenCover` của trình duyệt nhập truyện — xem `ImportBrowserCoverModifier`.
    func importBrowserCover<Browser: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder browser: @escaping (_ queueImport: @escaping ImportBrowserCoverModifier<Browser>.Handler) -> Browser,
        onImport: @escaping ImportBrowserCoverModifier<Browser>.Handler
    ) -> some View {
        modifier(ImportBrowserCoverModifier(isPresented: isPresented, browser: browser, onImport: onImport))
    }
}
