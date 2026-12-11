import SwiftUI
import UIKit

/// Khối chữ **bôi đen được** của màn đọc diễn đàn / tin tức (1.3.1286, anh Bửu: "thêm các option bôi đen của reader cho tin
/// tức/diễn đàn") — thay `Text` của `RichBlockView` khi môi trường có `RichTextSelectionController`.
///
/// - Cùng khuôn text view của Reader (`ReaderTextView`): `AutoSizingTextView` TextKit 1, chỉ đọc, chặn menu hệ thống
///   (Speak / Look Up…) để bong bóng riêng (`ForumNewsSelectionMenu`) hiện thay; tắt rung khi kéo chọn.
/// - Vùng chọn báo lên `RichTextSelectionController` sau 0,12 s ngón tay dừng (như Reader), kèm khung dọc theo toạ độ màn;
///   bỏ chọn ⇒ báo ngay. Đang có vùng chọn thì theo dõi vị trí cuộn của `ScrollView` cha để bong bóng đi theo.
/// - Link trong chữ: chạm ⇒ `onOpenURL` (trình duyệt trong app) qua bộ nhận chạm riêng tra thuộc tính `.link` dưới ngón tay
///   — không trông vào tương tác link của UIKit, vì lớp cha `ReaderUITextView` chặn `UITextInteraction` chỉ đọc (Reader không
///   có link nên chưa ai thử đường đó); nhấn giữ link không mở menu xem trước.
/// - Chữ đổi (dịch xong, đổi gốc / dịch, đổi cỡ chữ) ⇒ bỏ vùng chọn đang có.
/// - Vệt câu TTS (1.3.1291): khối có `blockKey` đăng ký với `RichTTSHighlightCenter`, vệt tô thẳng trên `textStorage`
///   (`applyTTSHighlight`) — không qua SwiftUI.
struct RichSelectableText: UIViewRepresentable {
    let text: NSAttributedString
    /// Chữ thô của khối (chưa phồn → giản, chưa dịch) — panel Dịch dựng câu gốc từ đây.
    let original: String
    /// Chữ đang hiện (`text.string`).
    let shown: String
    /// Khoá khối (`ForumNewsTTSScript`) — Nghe từ chỗ bôi đen, tô câu TTS; `nil` = khối không đọc / không khoá.
    let blockKey: String?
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
        let linkTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLinkTap(_:)))
        linkTap.cancelsTouchesInView = false
        linkTap.delegate = context.coordinator
        textView.addGestureRecognizer(linkTap)
        return textView
    }

    func updateUIView(_ uiView: UITextView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        let textChanged = coordinator.lastText.map { !$0.isEqual(to: text) } ?? true
        if textChanged {
            let hadSelection = uiView.selectedRange.length > 0
            coordinator.lastText = text
            coordinator.cachedWidth = nil
            coordinator.cachedHeight = nil
            coordinator.forgetTTSHighlight()
            uiView.attributedText = text
            uiView.selectedRange = NSRange(location: 0, length: 0)
            uiView.invalidateIntrinsicContentSize()
            if hadSelection { coordinator.publishDeselect() }
        }
        // Đăng ký vệt TTS khi chữ / khoá đổi (chữ mới mất vệt cũ ⇒ tô lại nếu là khối đang đọc).
        if textChanged || coordinator.registeredKey != blockKey {
            if let old = coordinator.registeredKey, old != blockKey {
                RichTTSHighlightCenter.shared.unregister(coordinator, key: old)
            }
            coordinator.registeredKey = blockKey
            if let blockKey { RichTTSHighlightCenter.shared.register(coordinator, key: blockKey) }
        }
    }

    static func dismantleUIView(_ uiView: UITextView, coordinator: Coordinator) {
        uiView.delegate = nil
        coordinator.stopTracking()
        coordinator.parent.controller.update(nil, from: uiView)
        if let key = coordinator.registeredKey { RichTTSHighlightCenter.shared.unregister(coordinator, key: key) }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate, UIGestureRecognizerDelegate {
        var parent: RichSelectableText
        weak var textView: UITextView?
        var lastText: NSAttributedString?
        var cachedWidth: CGFloat?
        var cachedHeight: CGFloat?
        private var debounce: DispatchWorkItem?
        private var offsetObservation: NSKeyValueObservation?
        /// Khoá đã đăng ký với `RichTTSHighlightCenter`.
        var registeredKey: String?
        /// Vùng đang tô vệt TTS (để gỡ đúng chỗ, trả lại nền / màu gốc — chữ mã có nền riêng).
        private var highlightedRange: NSRange?

        init(_ parent: RichSelectableText) {
            self.parent = parent
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            let range = textView.selectedRange
            guard range.length > 0 else {
                publishDeselect()
                return
            }
            // Không lọc "vùng chọn y như lần trước": bỏ chọn bằng code (`RichTextSelectionController.clear`) có thể không gọi
            // delegate ⇒ chọn lại đúng chỗ cũ sẽ bị lọc mất, không hiện bong bóng. Nhịp chờ dưới đã gộp lần báo trùng.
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
            // Link do `handleLinkTap` mở — trả `nil` để UIKit (nếu còn đường link) không mở thêm lần nữa.
            guard case .link = textItem.content else { return defaultAction }
            return nil
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }

        /// Chạm một lần trúng chữ mang `.link` (không đang bôi đen) ⇒ mở link.
        @objc func handleLinkTap(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended, let textView = recognizer.view as? UITextView,
                  textView.selectedRange.length == 0,
                  let url = Self.link(at: recognizer.location(in: textView), in: textView) else { return }
            parent.onOpenURL(url.absoluteString)
        }

        /// Link dưới điểm chạm (TextKit 1): điểm phải nằm trong khung glyph, không chỉ gần nhất.
        private static func link(at point: CGPoint, in textView: UITextView) -> URL? {
            let layoutManager = textView.layoutManager
            let container = textView.textContainer
            let location = CGPoint(x: point.x - textView.textContainerInset.left,
                                   y: point.y - textView.textContainerInset.top)
            guard textView.textStorage.length > 0 else { return nil }
            let glyphIndex = layoutManager.glyphIndex(for: location, in: container)
            let glyphRect = layoutManager.boundingRect(forGlyphRange: NSRange(location: glyphIndex, length: 1), in: container)
            guard glyphRect.contains(location) else { return nil }
            let characterIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)
            guard characterIndex < textView.textStorage.length else { return nil }
            let value = textView.textStorage.attribute(.link, at: characterIndex, effectiveRange: nil)
            if let url = value as? URL { return url }
            return (value as? String).flatMap { URL(string: $0) }
        }

        func textView(_ textView: UITextView, menuConfigurationFor textItem: UITextItem,
                      defaultMenu: UIMenu) -> UITextItem.MenuConfiguration? {
            nil
        }

        // MARK: - Vệt câu TTS

        /// Tô vệt câu TTS (`nil` = gỡ). Vùng: dòng con `target.segment` của chữ đang hiện; chữ TTS của dòng khớp chữ dòng con
        /// ⇒ đúng vùng câu, không khớp (dịch khác, chưa có vùng) ⇒ cả dòng con, vệt nhạt.
        func applyTTSHighlight(_ target: RichTTSHighlightCenter.Target?, style: RichTTSHighlightCenter.Style) {
            guard let storage = textView?.textStorage else { return }
            let placement = target.flatMap { Self.highlightPlacement(for: $0, in: storage.string) }
            guard highlightedRange != nil || placement != nil else { return }
            storage.beginEditing()
            if let old = highlightedRange, NSMaxRange(old) <= storage.length { restoreAttributes(in: old, of: storage) }
            highlightedRange = nil
            if let placement, NSMaxRange(placement.range) <= storage.length {
                storage.addAttribute(.backgroundColor, value: placement.exact ? style.color : style.faintColor,
                                     range: placement.range)
                if let textColor = style.textColor {
                    storage.addAttribute(.foregroundColor, value: textColor, range: placement.range)
                }
                highlightedRange = placement.range
            }
            storage.endEditing()
        }

        /// Chữ vừa thay (vệt cũ mất theo) — quên vùng cũ, đừng "trả lại" thuộc tính lên chữ mới.
        func forgetTTSHighlight() {
            highlightedRange = nil
        }

        private func restoreAttributes(in range: NSRange, of storage: NSTextStorage) {
            storage.removeAttribute(.backgroundColor, range: range)
            guard let original = lastText, NSMaxRange(range) <= original.length else { return }
            original.enumerateAttributes(in: range) { attributes, subrange, _ in
                if let background = attributes[.backgroundColor] {
                    storage.addAttribute(.backgroundColor, value: background, range: subrange)
                }
                if let foreground = attributes[.foregroundColor] {
                    storage.addAttribute(.foregroundColor, value: foreground, range: subrange)
                }
            }
        }

        private static func highlightPlacement(for target: RichTTSHighlightCenter.Target,
                                               in text: String) -> (range: NSRange, exact: Bool)? {
            let segments = text.components(separatedBy: "\n")
            guard segments.indices.contains(target.segment) else { return nil }
            var start = 0
            for index in 0..<target.segment { start += (segments[index] as NSString).length + 1 }
            let raw = segments[target.segment] as NSString
            let trimmed = (raw as String).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            let lineStart = start + raw.range(of: trimmed).location
            let lineLength = (trimmed as NSString).length
            if let range = target.range, range.location != NSNotFound, NSMaxRange(range) <= lineLength,
               target.spokenText?.trimmingCharacters(in: .whitespacesAndNewlines) == trimmed {
                return (NSRange(location: lineStart + range.location, length: range.length), true)
            }
            return (NSRange(location: lineStart, length: lineLength), false)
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
                    blockKey: parent.blockKey,
                    range: range,
                    minY: min(first.minY, last.minY),
                    maxY: max(first.maxY, last.maxY)
                ),
                from: textView
            )
        }
    }
}
