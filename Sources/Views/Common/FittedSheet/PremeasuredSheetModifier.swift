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
        /// Chưa trình bày được (chỗ giữ chưa vào cửa sổ, UIKit đang bận một lượt trình bày / đóng khác) ⇒ thử lại mỗi
        /// 0,1 s, tối đa 1 s rồi bỏ: hạ cờ + `onDismiss` — kẻo cờ kẹt "đang mở" mà không có sheet (hub / sheet phủ không mở
        /// lại được nữa).
        private static let maxPresentRetries = 10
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

        /// Đưa trạng thái UIKit về đúng cờ của nơi trình bày.
        func sync() {
            guard !isDismissing else { return } // đóng xong sẽ gọi lại
            let config = latest
            if config?.presentedID == nil { abandonedID = nil }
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
            guard let window = anchor?.view.window, let root = window.rootViewController else {
                retryOrAbandon(config, reason: "chỗ giữ chưa vào cửa sổ")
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
            sheet.onDismissedByUser = { [weak self, weak sheet] in
                guard let self, let sheet, self.controller === sheet else { return }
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
            top.present(sheet, animated: true)
            // UIKit từ chối (đang có lượt trình bày / đóng khác) ⇒ `presentingViewController` vẫn `nil`.
            guard sheet.presentingViewController != nil else {
                retryOrAbandon(config, reason: "UIKit chưa nhận trình bày")
                return
            }
            presentRetries = 0
            controller = sheet
            shownID = config.presentedID
        }

        private func retryOrAbandon(_ config: PremeasuredSheetAnchor, reason: String) {
            guard presentRetries < Self.maxPresentRetries else {
                AppLogger.shared.log("❌ [PreSheet] \(config.key): \(reason) — bỏ, hạ cờ")
                presentRetries = 0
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
                onDismiss?()
                self.sync()
            }
            guard let presenter = sheet.presentingViewController else {
                finish()
                return
            }
            isDismissing = true
            presenter.dismiss(animated: true) {
                MainActor.assumeIsolated { finish() }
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
