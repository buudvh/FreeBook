import SwiftUI
import UIKit

/// Khối chữ **bôi đen được** của màn đọc diễn đàn / tin tức (1.3.1286, anh Bửu: "thêm các option bôi đen của reader cho tin
/// tức/diễn đàn") — thay `Text` của `RichBlockView` khi môi trường có `RichTextSelectionController`.
///
/// - Cùng khuôn text view của Reader (`ReaderTextView`): `AutoSizingTextView` TextKit 1, chỉ đọc, chặn menu hệ thống
///   (Speak / Look Up…) để bong bóng riêng (`ForumNewsSelectionMenu`) hiện thay; tắt rung khi kéo chọn.
/// - Vùng chọn báo lên `RichTextSelectionController` sau 0,12 s ngón tay dừng (như Reader), kèm khung dọc theo toạ độ màn;
///   bỏ chọn ⇒ báo ngay. Đang có vùng chọn thì theo dõi vị trí cuộn của `ScrollView` cha để bong bóng đi theo.
/// - Link trong chữ: chạm ⇒ `onOpenURL` (trình duyệt trong app); nhấn giữ link không mở menu xem trước.
/// - Chữ đổi (dịch xong, đổi gốc / dịch, đổi cỡ chữ) ⇒ bỏ vùng chọn đang có.
struct RichSelectableText: UIViewRepresentable {
    let text: NSAttributedString
    /// Chữ thô của khối (chưa phồn → giản, chưa dịch) — panel Dịch dựng câu gốc từ đây.
    let original: String
    /// Chữ đang hiện (`text.string`).
    let shown: String
    let controller: RichTextSelectionController
    let onOpenURL: (String) -> Void

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        let coordinator = context.coordinator
        if let cachedWidth = coordinator.cachedWidth, let cachedHeight = coordinator.cachedHeight,
           abs(cachedWidth - width) < 0.1 {
            return CGSize(width: width, height: cachedHeight)
        }
        let height = ceil(uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
        coordinator.cachedWidth = width
        coordinator.cachedHeight = height
        return CGSize(width: width, height: height)
    }

    func makeUIView(context: Context) -> UITextView {
        let textView = AutoSizingTextView(usingTextLayoutManager: false)
        context.coordinator.textView = textView
        SelectionHapticsSilencer.silenceSelectionHaptics()
        textView.isEditable = false
        textView.isSelectable = true
        textView.isScrollEnabled = false
        textView.backgroundColor = .clear
        textView.delegate = context.coordinator
        textView.textContainerInset = .zero
        textView.textContainer.lineFragmentPadding = 0
        textView.textContainer.widthTracksTextView = true
        textView.textContainer.lineBreakMode = .byWordWrapping
        textView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textView.setContentCompressionResistancePriority(.required, for: .vertical)
        textView.spellCheckingType = .no
        textView.autocorrectionType = .no
        return textView
    }

    func updateUIView(_ uiView: UITextView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        guard coordinator.lastText.map({ !$0.isEqual(to: text) }) ?? true else { return }
        let hadSelection = uiView.selectedRange.length > 0
        coordinator.lastText = text
        coordinator.cachedWidth = nil
        coordinator.cachedHeight = nil
        uiView.attributedText = text
        uiView.selectedRange = NSRange(location: 0, length: 0)
        uiView.invalidateIntrinsicContentSize()
        if hadSelection { coordinator.publishDeselect() }
    }

    static func dismantleUIView(_ uiView: UITextView, coordinator: Coordinator) {
        uiView.delegate = nil
        coordinator.stopTracking()
        coordinator.parent.controller.update(nil, from: uiView)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: RichSelectableText
        weak var textView: UITextView?
        var lastText: NSAttributedString?
        var cachedWidth: CGFloat?
        var cachedHeight: CGFloat?
        private var lastRange: NSRange?
        private var debounce: DispatchWorkItem?
        private var offsetObservation: NSKeyValueObservation?

        init(_ parent: RichSelectableText) {
            self.parent = parent
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            let range = textView.selectedRange
            guard range.length > 0 else {
                lastRange = range
                publishDeselect()
                return
            }
            guard range != lastRange else { return }
            lastRange = range
            // Kéo chọn: UIKit lo kính lúp / tay nắm; ngón tay dừng 0,12 s mới báo lên để hiện bong bóng (như Reader).
            debounce?.cancel()
            let work = DispatchWorkItem { [weak self, weak textView] in
                MainActor.assumeIsolated {
                    guard let self, let textView, textView.selectedRange == range else { return }
                    self.startTracking(textView)
                    self.publish(textView)
                }
            }
            debounce = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
        }

        func textView(_ textView: UITextView, editMenuForTextIn range: NSRange,
                      suggestedActions: [UIMenuElement]) -> UIMenu? {
            nil
        }

        func textView(_ textView: UITextView, primaryActionFor textItem: UITextItem,
                      defaultAction: UIAction) -> UIAction? {
            guard case .link(let url) = textItem.content else { return defaultAction }
            return UIAction { [weak self] _ in
                MainActor.assumeIsolated { self?.parent.onOpenURL(url.absoluteString) }
            }
        }

        func textView(_ textView: UITextView, menuConfigurationFor textItem: UITextItem,
                      defaultMenu: UIMenu) -> UITextItem.MenuConfiguration? {
            nil
        }

        func publishDeselect() {
            debounce?.cancel()
            debounce = nil
            stopTracking()
            guard let textView else { return }
            parent.controller.update(nil, from: textView)
        }

        func stopTracking() {
            offsetObservation?.invalidate()
            offsetObservation = nil
        }

        /// Chỉ theo dõi cuộn khi đang có vùng chọn — lúc thường không khối nào giữ observer.
        private func startTracking(_ textView: UITextView) {
            guard offsetObservation == nil, let scrollView = textView.parentScrollView else { return }
            offsetObservation = scrollView.observe(\.contentOffset, options: [.new]) { [weak self] _, _ in
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        guard let self, let textView = self.textView, textView.selectedRange.length > 0 else { return }
                        self.publish(textView)
                    }
                }
            }
        }

        private func publish(_ textView: UITextView) {
            let range = textView.selectedRange
            guard range.length > 0, NSMaxRange(range) <= textView.textStorage.length,
                  let textRange = textView.selectedTextRange else {
                publishDeselect()
                return
            }
            // Khung dọc của cả vùng chọn (đầu → cuối) theo toạ độ màn — vùng chọn nhiều dòng thì bong bóng không đè lên.
            let first = textView.convert(textView.firstRect(for: textRange), to: nil)
            let last = textView.convert(textView.caretRect(for: textRange.end), to: nil)
            parent.controller.update(
                RichTextSelectionController.Selection(
                    original: parent.original,
                    shown: parent.shown,
                    range: range,
                    minY: min(first.minY, last.minY),
                    maxY: max(first.maxY, last.maxY)
                ),
                from: textView
            )
        }
    }
}
