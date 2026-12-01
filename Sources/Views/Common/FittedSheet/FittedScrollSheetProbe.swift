import SwiftUI
import UIKit

/// Đầu dò UIKit của `.fittedSheet(_:)` (cách đo `.scrollView`, 1.3.1191 — trước là `FittedScrollSheetModifier`): tìm **khung cuộn chính** của sheet (scroll view dọc có diện tích lớn nhất
/// trong bộ điều khiển chứa đầu dò — bảng của `Form` / `List`, hay scroll view của `ScrollView`), theo dõi `contentSize`
/// (KVO) và báo chiều cao sheet cần = phần ngoài khung + `contentSize.height`.
///
/// Phần ngoài khung = chiều cao view gốc của sheet − chiều cao khung cuộn (thanh tiêu đề / thanh dưới nằm ngoài khung) +
/// lề trên / dưới mà khung tự chừa (`adjustedContentInset` — thanh tiêu đề nằm đè, vạch home). Chỉ tính lại khi **không**
/// có bàn phím (theo thông báo bàn phím của hệ thống, và lề dưới không lớn hơn lề an toàn của cửa sổ) — bàn phím có thể
/// thu khung hoặc nới lề, tính lúc đó là sheet phình theo bàn phím; khung hẹp hơn 240pt (lượt bố cục tạm khi sheet vừa
/// mở) bỏ qua. Không thấy khung cuộn ⇒ không báo gì (sheet giữ nấc cũ).
struct FittedScrollSheetProbe: UIViewRepresentable {
    let onMeasure: (CGFloat) -> Void

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.onMeasure = onMeasure
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {
        uiView.onMeasure = onMeasure
        uiView.measureSoon()
    }

    final class ProbeView: UIView {
        /// Khung hẹp hơn chừng này ⇒ lượt bố cục tạm, bỏ.
        static let minimumWidth: CGFloat = 240

        var onMeasure: ((CGFloat) -> Void)?
        private weak var scrollView: UIScrollView?
        private var observation: NSKeyValueObservation?
        private var chrome: CGFloat?
        private var lastReported: CGFloat = 0
        private var pending = false
        private var keyboardVisible = false
        /// Gỡ khi rời cửa sổ (không gỡ trong `deinit` — thuộc tính gắn main actor).
        private var keyboardObservers: [NSObjectProtocol] = []

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else {
                observation = nil
                keyboardObservers.forEach { NotificationCenter.default.removeObserver($0) }
                keyboardObservers = []
                return
            }
            if keyboardObservers.isEmpty { observeKeyboard() }
            measureSoon()
        }

        private func observeKeyboard() {
            let center = NotificationCenter.default
            keyboardObservers = [
                center.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.keyboardVisible = true }
                },
                center.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated {
                        self?.keyboardVisible = false
                        self?.measureSoon()
                    }
                },
            ]
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            measureSoon()
        }

        /// Gộp nhiều lần gọi trong một nhịp vào một lần đo ở lượt chạy kế (sau khi bố cục xong).
        func measureSoon() {
            guard !pending else { return }
            pending = true
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    self?.pending = false
                    self?.measure()
                }
            }
        }

        private func measure() {
            guard let window else { return }
            if scrollView == nil { attach() }
            guard let scrollView, let root = Self.sheetRootView(of: self) else { return }
            guard scrollView.bounds.width >= Self.minimumWidth, scrollView.contentSize.height > 0 else { return }
            let frameInRoot = scrollView.convert(scrollView.bounds, to: root)
            let insets = scrollView.adjustedContentInset
            let safeBottom = window.safeAreaInsets.bottom
            if !keyboardVisible, insets.bottom <= safeBottom + 1 {
                chrome = max(0, root.bounds.height - frameInRoot.height) + insets.top + insets.bottom
            }
            guard let chrome else { return }
            let needed = chrome + scrollView.contentSize.height
            guard abs(needed - lastReported) > 0.5 else { return }
            lastReported = needed
            onMeasure?(needed)
        }

        private func attach() {
            guard let controller = Self.owningViewController(of: self),
                  let found = Self.primaryScrollView(in: controller.view, window: window) else { return }
            scrollView = found
            observation = found.observe(\.contentSize, options: [.new]) { [weak self] _, _ in
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { self?.measureSoon() }
                }
            }
        }

        // MARK: - Đọc cây UIKit

        private static func owningViewController(of view: UIView) -> UIViewController? {
            var responder: UIResponder? = view.next
            while let current = responder {
                if let controller = current as? UIViewController { return controller }
                responder = current.next
            }
            return nil
        }

        /// View gốc của sheet = view của bộ điều khiển trên cùng chứa đầu dò (bộ điều khiển được trình bày).
        private static func sheetRootView(of view: UIView) -> UIView? {
            guard var controller = owningViewController(of: view) else { return nil }
            while let parent = controller.parent { controller = parent }
            return controller.view
        }

        /// Scroll view dọc có diện tích nằm trong cửa sổ lớn nhất (bỏ ô chữ, dải chip cuộn ngang nhỏ).
        private static func primaryScrollView(in root: UIView?, window: UIWindow?) -> UIScrollView? {
            guard let root, let window else { return nil }
            var best: UIScrollView?
            var bestArea: CGFloat = 0
            var queue: [UIView] = [root]
            while !queue.isEmpty {
                let view = queue.removeFirst()
                if let scrollView = view as? UIScrollView, !(view is UITextView) {
                    let visible = scrollView.convert(scrollView.bounds, to: window).intersection(window.bounds)
                    let area = visible.isNull ? 0 : visible.width * visible.height
                    if area > bestArea, scrollView.bounds.height > 80 {
                        best = scrollView
                        bestArea = area
                    }
                    continue
                }
                queue.append(contentsOf: view.subviews)
            }
            return best
        }
    }
}
