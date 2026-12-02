import SwiftUI
import UIKit

/// Trình bày **sheet đo trước** (`PremeasuredSheetController`, 1.3.1193) thay cho `.sheet` của SwiftUI — cùng cách dùng:
/// `.premeasuredSheet(item:key:…)` / `.premeasuredSheet(isPresented:key:…)`. Chỗ gắn là view giữ chỗ (1×1 trong cửa sổ hub,
/// đĩa nghe, `OverlaySheetWindow`); sheet trình bày từ VC trên cùng của **cửa sổ chứa nó** (bắt đầu từ `rootViewController` ⇒
/// `presentedViewController` của container khác `nil` suốt lúc sheet mở — `hitTest` của cửa sổ hub / đĩa dựa vào đó).
///
/// - Bật cờ ⇒ dựng controller, **đo nội dung với bề ngang cửa sổ**, rồi mới `present` (sheet trượt lên đúng chiều cao).
/// - Hạ cờ (code) ⇒ đóng có hiệu ứng, `onDismiss` chạy **sau khi đóng xong**. Vuốt đóng ⇒ hạ cờ rồi `onDismiss` (mọi đường
///   đóng đều hạ cờ, như `.sheet`). Đổi sang mục khác lúc đang mở ⇒ đóng xong mới mở mục mới.
/// - Đang mở mà nơi trình bày vẽ lại ⇒ thay nội dung tại chỗ (giữ trạng thái SwiftUI của sheet).
/// - Nội dung tự đóng bằng `premeasuredSheetActions.dismiss` (1.3.1196) ⇒ như hạ cờ; bị đóng bằng đường khác (`dismiss` của
///   SwiftUI…) ⇒ như vuốt đóng (`viewDidDisappear` của controller).
/// - `scrollsWhenTall`: nội dung cao hơn màn thì cuộn (sheet hub có mục "Đang chạy" không giới hạn số ô). `startsLarge`:
///   mở thẳng trang lớn (hub mở thẳng trang Thông báo).
struct PremeasuredSheetAnchor: UIViewControllerRepresentable {
    let presentedID: AnyHashable?
    let key: String
    let scrollsWhenTall: Bool
    /// Mở thẳng ở trang lớn (nấc `.large`, không đo) — đọc lúc trình bày.
    let startsLarge: Bool
    /// Chỉ dựng khi `presentedID != nil`.
    let content: AnyView?
    let background: AnyView
    /// Hạ cờ ở nơi trình bày (người dùng vuốt đóng).
    let clear: () -> Void
    let onDismiss: () -> Void
    /// Luôn bọc `ScrollView` (sheet có ô nhập — xem `PremeasuredSheetController`).
    var alwaysScrolls = false

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
        controller.view.backgroundColor = .clear
        controller.view.isUserInteractionEnabled = false
        return controller
    }

    func updateUIViewController(_ anchor: UIViewController, context: Context) {
        context.coordinator.latest = self
        context.coordinator.anchor = anchor
        context.coordinator.sync()
    }

    static func dismantleUIViewController(_ anchor: UIViewController, coordinator: Coordinator) {
        // Chỗ giữ bị gỡ (cửa sổ huỷ) mà sheet còn mở ⇒ đóng, kẻo sheet mồ côi.
        coordinator.latest = nil
        coordinator.sync()
    }

    @MainActor
    final class Coordinator {
        /// Chưa trình bày được (chỗ giữ chưa vào cửa sổ, đang có màn mở / đóng) ⇒ thử lại mỗi 0,1 s, tối đa 2 s rồi bỏ: hạ
        /// cờ + `onDismiss` — kẻo cờ kẹt "đang mở" mà không có sheet (hub / sheet phủ không mở lại được nữa).
        ///
        /// 1.3.1198 (log máy anh Bửu: "Sửa thông tin truyện" hiện **2 lần**, mở ngay sau khi sheet Tuỳ chọn truyện bấm ✎ đang
        /// đóng): `present` lúc còn màn đang đóng ⇒ UIKit **hoãn** chứ không từ chối (`presentingViewController` còn `nil`),
        /// bản cũ tưởng bị từ chối nên dựng thêm 11 controller trong 1,3 s ⇒ vài bản được UIKit mở muộn. Nay: còn màn đang
        /// mở / đóng trong chuỗi trình bày ⇒ **chưa** gọi `present`, chờ; đã gọi mà UIKit chưa nhận ⇒ giữ đúng controller đó
        /// (`pendingSheet`), lần sau nhận lại chứ không dựng bản mới; bỏ cuộc / đổi mục ⇒ đóng nó nếu UIKit đã mở muộn.
        private static let maxPresentRetries = 20
        private static let retryDelay: TimeInterval = 0.1

        var latest: PremeasuredSheetAnchor?
        weak var anchor: UIViewController?
        private var controller: PremeasuredSheetController?
        private var shownID: AnyHashable?
        private var isDismissing = false
        private var presentRetries = 0
        private var isRetryScheduled = false
        /// Mục đã bỏ (không trình bày được) — không thử lại tới khi nơi trình bày hạ cờ.
        private var abandonedID: AnyHashable?
        /// Controller đã gọi `present` mà UIKit chưa nhận ngay (hoãn tới khi màn khác mở / đóng xong) + mục của nó.
        private var pendingSheet: PremeasuredSheetController?
        private var pendingID: AnyHashable?

        /// Đưa trạng thái UIKit về đúng cờ của nơi trình bày.
        func sync() {
            guard !isDismissing else { return } // đóng xong sẽ gọi lại
            let config = latest
            if config?.presentedID == nil { abandonedID = nil }
            if pendingSheet != nil, config?.presentedID != pendingID { dropPending() }
            if let controller {
                if let config, config.presentedID == shownID, let content = config.content {
                    controller.setContent(
                        content, background: config.background,
                        scrollsWhenTall: config.scrollsWhenTall, alwaysScrolls: config.alwaysScrolls
                    )
                    return
                }
                dismiss(controller, onDismiss: config?.onDismiss)
                return
            }
            guard let config, let id = config.presentedID, id != abandonedID, config.content != nil else { return }
            present(config)
        }

        private func present(_ config: PremeasuredSheetAnchor) {
            guard let content = config.content else { return }
            // Lượt trước UIKit hoãn: nay đã nhận ⇒ dùng đúng controller đó; chưa ⇒ chờ tiếp, không dựng bản thứ hai.
            if let pending = pendingSheet {
                if Self.isAccepted(pending) {
                    adopt(pending, config: config)
                } else {
                    retryOrAbandon(config, reason: "chờ UIKit nhận lượt trình bày trước")
                }
                return
            }
            guard let window = anchor?.view.window, let root = window.rootViewController else {
                retryOrAbandon(config, reason: "chỗ giữ chưa vào cửa sổ")
                return
            }
            // Còn màn đang mở / đóng (vd sheet vừa bấm ✎ còn trượt xuống) ⇒ chờ nó xong rồi mới `present`.
            if Self.isTransitioning(from: root) {
                retryOrAbandon(config, reason: "đang có màn mở / đóng")
                return
            }
            var top = root
            while let next = top.presentedViewController, !next.isBeingDismissed {
                top = next
            }
            let sheet = PremeasuredSheetController(key: config.key, startsLarge: config.startsLarge)
            sheet.setContent(
                content, background: config.background,
                scrollsWhenTall: config.scrollsWhenTall, alwaysScrolls: config.alwaysScrolls
            )
            let width = window.windowScene?.coordinateSpace.bounds.width ?? window.bounds.width
            sheet.premeasure(width: width)
            // Sheet chồng lên màn đã được trình bày (màn toàn màn, sheet khác) ⇒ log chuỗi màn lúc mở / đóng
            // (`PresentationChainProbe`, 1.3.1204).
            let chainWindow: UIWindow? = top.presentingViewController != nil ? window : nil
            let key = config.key
            sheet.onDismissedByUser = { [weak self, weak sheet, weak chainWindow] in
                guard let self, let sheet, self.controller === sheet else { return }
                PresentationChainProbe.logNowAndLater("vuốt đóng", key: key, window: chainWindow)
                self.controller = nil
                self.shownID = nil
                // Hạ cờ ⇒ nơi trình bày vẽ lại ⇒ `updateUIViewController` đồng bộ tiếp (đừng `sync()` ở đây: `latest` còn
                // là cấu hình "đang mở" ⇒ sẽ mở lại sheet vừa vuốt đóng).
                self.latest?.clear()
                self.latest?.onDismiss()
            }
            // Nội dung xin đóng ⇒ hạ cờ ⇒ `updateUIViewController` ⇒ `sync()` đóng có hiệu ứng rồi `onDismiss`.
            sheet.requestDismiss = { [weak self, weak sheet] in
                guard let self, let sheet, self.controller === sheet else { return }
                self.latest?.clear()
            }
            top.present(sheet, animated: true) { [weak chainWindow] in
                MainActor.assumeIsolated {
                    PresentationChainProbe.log("mở xong", key: key, window: chainWindow)
                }
            }
            // UIKit chưa nhận ngay ⇒ giữ controller này (có thể được mở muộn), lần thử sau nhận lại nó.
            guard Self.isAccepted(sheet) else {
                pendingSheet = sheet
                pendingID = config.presentedID
                retryOrAbandon(config, reason: "UIKit chưa nhận trình bày")
                return
            }
            adopt(sheet, config: config)
        }

        private func adopt(_ sheet: PremeasuredSheetController, config: PremeasuredSheetAnchor) {
            pendingSheet = nil
            pendingID = nil
            presentRetries = 0
            controller = sheet
            shownID = config.presentedID
        }

        /// Bỏ lượt đang chờ (bỏ cuộc / nơi trình bày đổi mục / hạ cờ); UIKit đã mở muộn thì đóng luôn, kẻo sheet mồ côi.
        private func dropPending() {
            guard let pending = pendingSheet else { return }
            pendingSheet = nil
            pendingID = nil
            pending.onDismissedByUser = nil
            pending.requestDismiss = nil
            if let presenter = pending.presentingViewController {
                AppLogger.shared.log("❌ [PreSheet] \(pending.key): UIKit mở muộn lượt đã bỏ — đóng")
                presenter.dismiss(animated: false)
            }
        }

        private static func isAccepted(_ sheet: UIViewController) -> Bool {
            sheet.presentingViewController != nil || sheet.isBeingPresented
        }

        /// Có màn nào trong chuỗi trình bày đang trượt lên / xuống.
        private static func isTransitioning(from root: UIViewController) -> Bool {
            var current: UIViewController? = root
            while let controller = current {
                if controller.isBeingPresented || controller.isBeingDismissed { return true }
                current = controller.presentedViewController
            }
            return false
        }

        private func retryOrAbandon(_ config: PremeasuredSheetAnchor, reason: String) {
            guard presentRetries < Self.maxPresentRetries else {
                AppLogger.shared.log("❌ [PreSheet] \(config.key): \(reason) — bỏ, hạ cờ")
                presentRetries = 0
                dropPending()
                abandonedID = config.presentedID
                // Không ghi state giữa lượt cập nhật của SwiftUI.
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        config.clear()
                        config.onDismiss()
                    }
                }
                return
            }
            presentRetries += 1
            guard !isRetryScheduled else { return }
            isRetryScheduled = true
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.retryDelay) { [weak self] in
                MainActor.assumeIsolated {
                    self?.isRetryScheduled = false
                    self?.sync()
                }
            }
        }

        private func dismiss(_ sheet: PremeasuredSheetController, onDismiss: (() -> Void)?) {
            sheet.onDismissedByUser = nil
            sheet.requestDismiss = nil
            let finish: () -> Void = { [weak self] in
                guard let self else { return }
                self.controller = nil
                self.shownID = nil
                self.isDismissing = false
                // Việc nội dung hẹn chạy sau khi đóng (`dismissThen`) đi trước `onDismiss` của nơi trình bày.
                let after = sheet.afterDismiss
                sheet.afterDismiss = nil
                after?()
                onDismiss?()
                self.sync()
            }
            guard let presenter = sheet.presentingViewController else {
                finish()
                return
            }
            let chainWindow: UIWindow? = presenter.presentingViewController != nil ? presenter.view.window : nil
            let key = sheet.key
            isDismissing = true
            presenter.dismiss(animated: true) { [weak chainWindow] in
                MainActor.assumeIsolated {
                    finish()
                    PresentationChainProbe.logNowAndLater("đóng xong", key: key, window: chainWindow)
                }
            }
        }
    }
}

extension View {
    /// Sheet đo trước theo `item` (như `.sheet(item:)`). `key`: tên sheet cho log + chiều cao dự phòng khi đo hỏng.
    func premeasuredSheet<Item: Identifiable, Sheet: View, Background: View>(
        item: Binding<Item?>,
        key: @escaping (Item) -> String,
        scrollsWhenTall: Bool = false,
        alwaysScrolls: Bool = false,
        startsLarge: Bool = false,
        onDismiss: @escaping () -> Void = {},
        @ViewBuilder background: () -> Background,
        @ViewBuilder content: @escaping (Item) -> Sheet
    ) -> some View {
        let current = item.wrappedValue
        return self.background(
            PremeasuredSheetAnchor(
                presentedID: current.map { AnyHashable($0.id) },
                key: current.map(key) ?? "",
                scrollsWhenTall: scrollsWhenTall,
                startsLarge: startsLarge,
                content: current.map { AnyView(content($0)) },
                background: AnyView(background()),
                clear: { item.wrappedValue = nil },
                onDismiss: onDismiss,
                alwaysScrolls: alwaysScrolls
            )
            .frame(width: 0, height: 0)
        )
    }

    /// Sheet đo trước theo cờ (như `.sheet(isPresented:)`).
    func premeasuredSheet<Sheet: View, Background: View>(
        isPresented: Binding<Bool>,
        key: String,
        scrollsWhenTall: Bool = false,
        alwaysScrolls: Bool = false,
        startsLarge: Bool = false,
        onDismiss: @escaping () -> Void = {},
        @ViewBuilder background: () -> Background,
        @ViewBuilder content: @escaping () -> Sheet
    ) -> some View {
        let shown = isPresented.wrappedValue
        return self.background(
            PremeasuredSheetAnchor(
                presentedID: shown ? AnyHashable(key) : nil,
                key: key,
                scrollsWhenTall: scrollsWhenTall,
                startsLarge: startsLarge,
                content: shown ? AnyView(content()) : nil,
                background: AnyView(background()),
                clear: { isPresented.wrappedValue = false },
                onDismiss: onDismiss,
                alwaysScrolls: alwaysScrolls
            )
            .frame(width: 0, height: 0)
        )
    }
}
