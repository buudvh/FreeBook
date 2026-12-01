import SwiftUI
import UIKit

/// Màn Sửa từ có **hàng phụ** (`accessoryRows` ở chế độ từ điển — hai hàng "Tiền tố" / "Hậu tố" khi mở từ màn duyệt Lọc
/// name local; mockup https://claude.ai/artifact/JwiiU3XFYTk7Rz1hAMS7G2 khung M2, mục C10) và màn Sửa từ **chế độ danh sách**
/// (Hậu tố, Tiền tố, Không phải name, Danh sách họ, token tùy chọn — cả lúc Sửa lẫn Thêm; 2026-11-29, anh Bửu: "Tôi yêu cầu
/// sheet sửa từ hiển thị vừa đủ sao bạn làm full", trước đó danh sách luôn mở toàn màn) mở ở nấc **cao đúng nội dung** — từ
/// tiêu đề tới nút Cập nhật / Thêm + hàng tra cứu ngoài —, tối đa toàn màn, vẫn kéo lên `.large` được. Luồng AI và từ điển
/// giữ nấc cũ (`.medium`/`.large`).
///
/// Cách đo (iOS 17: `GeometryReader` + `PreferenceKey`, `onGeometryChange` cần iOS 18):
/// - Sheet mở ở nấc tạm **đã biết giá trị** (`FittedDetent.openHeight`) ⇒ số đo đầu tiên của vùng cuộn cho ra phần đầu
///   sheet ngoài vùng cuộn (thanh tiêu đề, và lề dưới nếu nấc có tính) = nấc tạm − vùng cuộn, **một lần rồi giữ**. Không
///   phải luật "nấc `.height` có tính lề dưới hay không", cũng không lấy hai số đo ở hai callback khác nhau (cặp lệch nhịp
///   lúc bàn phím trượt lên sẽ thổi phồng phần đầu). Lúc mở, luồng có hàng phụ không tự focus ô nào nên chưa có bàn phím;
///   danh sách lúc Thêm focus ô chữ gốc ở lượt sau `onAppear` — số đo đầu dính bàn phím thì phần đầu ra ngoài khoảng ⇒ số
///   mặc định.
/// - Nấc vừa khít = phần đầu + chiều cao tự nhiên của nội dung trong `ScrollView` (không đổi theo bàn phím). **Theo nội dung
///   cả hai chiều** (1.3.1169, anh Bửu: "Sheet sửa từ, thêm từ còn quá cao, yêu cầu mấy lần cũng ko cải thiện được"): bản
///   1.3.1114–1168 khớp lần đầu rồi **chỉ nâng** — lần đo đầu rơi vào lúc sheet vừa mở, bố cục chưa ổn định (khung còn hẹp
///   nên chữ xuống nhiều dòng, dòng thông báo / ô gõ chữ gốc còn hiện) ⇒ nấc chốt cao hơn nội dung thật ~150pt rồi không
///   bao giờ hạ. Nay: số đo nội dung lúc khung còn hẹp hơn `minContentWidth` bị bỏ (`dictEntryEditMeasuredHeight(minWidth:)`);
///   nội dung cao lên ⇒ nâng ngay, thấp đi ≥ `lowerThreshold` ⇒ hạ (lệch nhỏ bỏ qua để gõ chữ không làm sheet rung). Mỗi
///   lần đổi nấc ghi một dòng `📐 [DictEdit]` (tối đa `maxLogLines` dòng mỗi lần mở) để soi trên máy.
/// - **Giữ nấc suốt lúc bàn phím hiện** (1.3.1172, sau báo lỗi của anh Bửu: "mở thêm sửa từ màn sửa từ thì lần đầu bấm vào ô
///   nhập nghĩa bàn phím hiển lên rồi bị tắt"): từ `keyboardWillShow` tới `keyboardWillHide` số đo chỉ được ghi lại, bàn phím
///   ẩn mới áp. **Không phải nguyên nhân đã xác nhận** — bản này ra máy mà anh báo lỗi vẫn còn (1.3.1176 thêm bộ giữ focus
///   `+FocusGuard` và log); giữ vì đổi bộ nấc lúc bàn phím trượt lên vốn không nên. Khung vùng cuộn co / giãn theo bàn phím
///   không ghi `@State` thừa (`needsViewport`). Nấc đang chọn bị đổi từ ngoài (kéo tay, hệ thống) ⇒ một dòng log.
/// - **Không đổi nấc lúc sheet còn đang trượt lên** (1.3.1171): số đo trong lúc trình bày chỉ được ghi lại, nấc đổi **một lần**
///   khi sheet trình bày xong (`OpeningProbe` — `viewDidAppear` của bộ điều khiển con; dự phòng `openingFallback` giây sau
///   `onAppear`). Bản này nhắm lỗi màn Thêm / Sửa mở từ màn Quản lý tiền tố, hậu tố "hiện rồi tự đóng" — **không ăn** trên
///   máy; 1.3.1176 bỏ hẳn sheet lớp ba đó (`LocalNameFilterAffixManagerEditor`). Nấc lúc mở = nấc vừa khít lần trước của
///   **cùng kiểu màn** (`openingHeights`, khoá theo danh sách / hàng phụ / badge / kiểu mở new · source · edit) — từ 1.3.1189
///   nhớ qua các lần mở app (`+OpeningHeights`: cú co / giãn sau khi mở chính là "nháy như tải lại" của màn Thêm hậu tố) ⇒
///   chỉ lần mở đầu tiên của mỗi kiểu màn trên máy mới phải đổi nấc.
/// - **Có sheet / hộp thoại khác phủ lên thì không đổi gì** (1.3.1176): màn Sửa từ đang trình bày sheet con (Thêm / Sửa tiền
///   tố, hậu tố, Quản lý, tra cứu, alert — `ProbeBox.isCovered`) ⇒ bỏ qua `keyboardWillShow` (bàn phím của sheet con) và giữ
///   nấc, số đo áp khi sheet con đóng (`waitUntilUncovered` hỏi lại mỗi `coverPollInterval` giây). Trước đó bàn phím của sheet
///   con làm màn bên dưới ghi `@State` và vẽ lại ngay giữa lúc bàn phím trượt lên.
/// - Nấc đang chọn luôn nằm trong bộ nấc: nấc vừa khít đổi thì chỉ dời lựa chọn khi nó đang ở nấc vừa khít cũ; người dùng
///   đã kéo lên `.large` thì để yên.
extension DictEntryEditSheet {
    /// `true` ⇒ mở nấc vừa khít (chế độ từ điển có hàng phụ, hoặc chế độ danh sách). `accessoryRows` / `listMode` là `let` ⇒
    /// nhánh cố định suốt đời sheet.
    var usesFittedDetent: Bool { accessoryRows != nil || listMode != nil }

    /// Chỉ số đo đầu tiên được dùng ⇒ sau đó thôi ghi `@State` (khung co / giãn theo bàn phím không làm sheet vẽ lại thừa).
    func fittedViewportHeightDidChange(_ height: CGFloat) {
        guard usesFittedDetent, fitting.needsViewport else { return }
        fitting.recordViewport(height)
    }

    func fittedContentHeightDidChange(_ height: CGFloat) {
        guard usesFittedDetent else { return }
        fitting.recordContent(height)
    }

    /// Trạng thái nấc vừa khít (một `@State` của sheet).
    struct FittedDetent {
        /// Nấc tạm lúc mở khi chưa có nấc của lần trước (≈ nửa màn, nhỏ hơn nấc toàn màn của mọi iPhone dọc).
        static let initialHeight: CGFloat = 420
        /// Phần đầu đo được ngoài khoảng này ⇒ dùng số mặc định. Sàn 44 = ít nhất một thanh điều hướng: nấc tạm bị hệ thống
        /// kẹp (máy nằm ngang…) hay khung vùng cuộn tính cả chỗ thanh tiêu đề sẽ cho số ~0 / ~34 (lề dưới), dùng là nội
        /// dung bị thanh tiêu đề che. Trần 110 = thanh tiêu đề (~56) + lề dưới (34) + dư (1.3.1169 hạ từ 140: phần đầu đo
        /// nhầm từng cộng thêm tới ~80pt vào nấc).
        static let headerRange: ClosedRange<CGFloat> = 44...110
        static let fallbackHeader: CGFloat = 56
        /// Nội dung đo lúc khung hẹp hơn chừng này (lượt bố cục tạm khi sheet vừa mở) không dùng — iPhone hẹp nhất 320pt
        /// trừ lề 2 × 16 còn 288.
        static let minContentWidth: CGFloat = 240
        /// Hạ nấc chỉ khi nội dung thấp đi ít nhất chừng này.
        static let lowerThreshold: CGFloat = 8
        static let maxLogLines = 8
        /// `OpeningProbe` chưa báo trình bày xong sau chừng này giây kể từ `onAppear` ⇒ coi như đã xong (sheet trượt lên
        /// mất ~0,4 s; phòng khi `viewDidAppear` của đầu dò không tới thì sheet không kẹt ở nấc lúc mở).
        static let openingFallback: TimeInterval = 0.8
        /// Đang chờ sheet con đóng (`isDeferredByCover`) ⇒ hỏi lại sau chừng này giây.
        static let coverPollInterval: TimeInterval = 0.4
        /// Nấc vừa đổi lúc mở xong ⇒ chờ chừng này giây (sheet co / giãn xong) rồi mới focus ô chữ gốc (`+FocusGuard`).
        static let focusDelayAfterFit: TimeInterval = 0.35

        // Nấc lúc mở theo kiểu màn (`openingHeights`, nhớ qua các lần mở app) ở `+OpeningHeights` (1.3.1189).

        private let cacheKey: String
        /// Nấc lúc mở (đã biết giá trị) — phần đầu = nấc này − số đo vùng cuộn đầu tiên.
        private let openHeight: CGFloat
        /// Nấc vừa khít đang dùng (nấc lúc mở cho tới lần khớp đầu).
        private(set) var height: CGFloat
        var selection: PresentationDetent
        /// Phần đầu sheet ngoài vùng cuộn — tính một lần từ số đo vùng cuộn đầu tiên.
        private var header: CGFloat?
        /// Số đo vùng cuộn đầu tiên (chỉ để ghi log lần khớp đầu).
        private var openViewport: CGFloat = 0
        private var contentHeight: CGFloat = 0
        private var hasFitted = false
        private var logLines = 0
        /// Sheet còn đang trượt lên ⇒ chỉ ghi số đo, chưa đổi nấc (`finishOpening`).
        private(set) var isOpening = true
        /// Bàn phím đang hiện ⇒ chỉ ghi số đo, chưa đổi nấc (`setKeyboardVisible`).
        private(set) var isKeyboardVisible = false
        /// Đã ghi dòng "giữ nấc vì bàn phím" của lượt bàn phím này.
        private var hasLoggedKeyboardHold = false
        /// Bộ điều khiển của đầu dò `OpeningProbe` — hỏi sheet có đang bị phủ không. Lớp (tham chiếu) ⇒ mọi bản sao của
        /// struct dùng chung.
        let probe = ProbeBox()
        /// Cần đổi nấc mà sheet đang bị phủ ⇒ chờ (`resumeAfterCover`).
        private(set) var isDeferredByCover = false

        /// `list` / `accessory` / `badge` / `isNew` chỉ để chọn nấc lúc mở theo kiểu màn (cùng danh sách, cùng có hàng phụ,
        /// cùng kiểu mở ⇒ chiều cao gần như nhau). Kiểu mở của danh sách tách ba (1.3.1189): thêm với ô chữ gốc trống
        /// (`new`), **thêm từ một name** (`source` — trước đây chung khoá `edit` với Sửa nên hai màn đè nấc của nhau, mỗi
        /// lần xen kẽ lại co / giãn sau khi mở), sửa mục có sẵn (`edit`).
        init(list: DictEntryEditListMode?, accessory: Bool, badge: String?, isNew: Bool) {
            let mode = isNew ? "new" : (list?.addsFromSource == true ? "source" : "edit")
            let key = "\(list != nil ? "list" : "dict")|\(accessory ? "accessory" : "-")|\(badge ?? "")|\(mode)"
            let start = Self.openingHeights[key] ?? Self.initialHeight
            cacheKey = key
            openHeight = start
            height = start
            selection = .height(start)
        }

        var detents: Set<PresentationDetent> { [.height(height), .large] }

        /// Chưa có số đo vùng cuộn đầu tiên (phần đầu chưa tính).
        var needsViewport: Bool { header == nil }

        mutating func recordViewport(_ viewport: CGFloat) {
            guard header == nil, viewport > 0 else { return }
            openViewport = viewport
            let measured = openHeight - viewport
            header = Self.headerRange.contains(measured) ? measured : Self.fallbackHeader
            refit()
        }

        mutating func recordContent(_ content: CGFloat) {
            guard content > 0 else { return }
            contentHeight = content
            refit()
        }

        /// Sheet đã trình bày xong (`OpeningProbe` hoặc hẹn giờ dự phòng) ⇒ áp số đo mới nhất. Gọi lại nhiều lần vô hại.
        mutating func finishOpening() {
            guard isOpening else { return }
            isOpening = false
            let before = height
            refit(note: " (sau khi mở xong)")
            adjustedAtOpening = height != before
        }

        /// Lúc mở xong nấc có đổi không (sheet đang co / giãn ⇒ việc chờ mở xong đợi thêm `focusDelayAfterFit`).
        private(set) var adjustedAtOpening = false

        /// `keyboardWillShow` / `keyboardWillHide` (mọi bàn phím của app — kể cả của sheet lồng phía trên). Ẩn ⇒ áp số đo
        /// đã giữ.
        mutating func setKeyboardVisible(_ visible: Bool) {
            guard visible != isKeyboardVisible else { return }
            isKeyboardVisible = visible
            if visible {
                hasLoggedKeyboardHold = false
            } else {
                refit(note: " (sau khi bàn phím ẩn)")
            }
        }

        /// Sheet con đã đóng (`waitUntilUncovered`) ⇒ áp số đo đã giữ.
        mutating func resumeAfterCover() {
            guard isDeferredByCover else { return }
            isDeferredByCover = false
            refit(note: " (sau khi sheet con đóng)")
        }

        /// Nấc đang chọn đổi (onChange): khác nấc vừa khít ⇒ do người dùng kéo hoặc hệ thống đổi — ghi log để soi trên máy.
        mutating func noteSelection(_ detent: PresentationDetent) {
            guard detent != .height(height) else { return }
            let name = detent == .large ? "toàn màn" : "nấc khác"
            log("Nấc đang chọn đổi từ ngoài (kéo tay / hệ thống) ⇒ \(name) · nấc vừa khít \(Int(height))"
                + (isKeyboardVisible ? " · bàn phím đang hiện" : ""))
        }

        private mutating func refit(note: String = "") {
            guard !isOpening, let header, contentHeight > 0 else { return }
            let target = (header + contentHeight).rounded(.up)
            // Nâng khi cao hơn > 0,5pt; hạ khi thấp hơn ≥ `lowerThreshold` (lần đầu: lệch nào cũng khớp).
            let delta = target - height
            let shouldApply = hasFitted ? (delta > 0.5 || delta <= -Self.lowerThreshold) : abs(delta) > 0.5
            if isKeyboardVisible {
                // Đổi bộ nấc lúc bàn phím đang trượt lên làm ô đang gõ mất focus ⇒ chờ bàn phím ẩn.
                if (shouldApply || !hasFitted) && !hasLoggedKeyboardHold {
                    hasLoggedKeyboardHold = true
                    log("Bàn phím đang hiện — giữ nấc \(Int(height)), chờ bàn phím ẩn (nội dung cần \(Int(target)))")
                }
                return
            }
            if (shouldApply || !hasFitted) && probe.isCovered {
                // Sheet con / alert đang phủ lên: không đổi bộ nấc của sheet bên dưới lúc đó ⇒ chờ nó đóng.
                if !isDeferredByCover {
                    isDeferredByCover = true
                    log("Có sheet con phủ lên — giữ nấc \(Int(height)), chờ sheet con đóng (nội dung cần \(Int(target)))")
                }
                return
            }
            isDeferredByCover = false
            if !hasFitted || shouldApply {
                let headerSource = openHeight - openViewport == header ? "đo" : "mặc định"
                log("Nấc vừa khít \(hasFitted ? "đổi" : "lần đầu")\(note): \(Int(height)) ⇒ \(Int(target))"
                    + " · nấc lúc mở \(Int(openHeight)) · vùng cuộn đầu \(Int(openViewport))"
                    + " · phần đầu \(Int(header)) (\(headerSource)) · nội dung \(Int(contentHeight))")
            }
            hasFitted = true
            if shouldApply {
                let followsFitted = selection == .height(height)
                height = target
                if followsFitted { selection = .height(target) }
            }
            Self.rememberOpeningHeight(height, for: cacheKey)
        }

        private mutating func log(_ message: String) {
            guard logLines < Self.maxLogLines else { return }
            logLines += 1
            AppLogger.shared.log("📐 [DictEdit] " + message)
        }
    }

    /// Giữ bộ điều khiển của `OpeningProbe` (yếu) để hỏi sheet chứa nó có đang trình bày sheet / hộp thoại khác không.
    /// Không gắn actor (struct `FittedDetent` không chạy trên actor nào); mọi lời gọi đều ở main (view, `onReceive`, hẹn
    /// giờ trên `DispatchQueue.main`).
    final class ProbeBox: @unchecked Sendable {
        weak var controller: UIViewController?
        /// Việc chờ sheet mở xong + khớp nấc (focus ô chữ gốc của màn Thêm — `focusKeyFieldWhenOpened`); nhận "nấc vừa đổi".
        /// Chạy một lần rồi xoá.
        var afterOpening: ((Bool) -> Void)?

        /// `true` ⇒ sheet chứa đầu dò đang trình bày sheet / alert khác (gốc cây bộ điều khiển có `presentedViewController`).
        var isCovered: Bool {
            MainActor.assumeIsolated {
                guard var root = controller else { return false }
                while let parent = root.parent { root = parent }
                return root.presentedViewController != nil
            }
        }

        /// `true` ⇒ sheet chứa đầu dò đang đóng (lưu, vuốt xuống, `dismiss()` của nơi bọc) — bộ giữ focus không focus lại.
        var isDismissing: Bool {
            MainActor.assumeIsolated {
                guard var root = controller else { return false }
                while let parent = root.parent { root = parent }
                return root.isBeingDismissed
            }
        }
    }

    /// Báo khi sheet **trình bày xong** — `viewDidAppear` của bộ điều khiển con chạy lúc sheet trượt lên xong (lúc sheet
    /// phủ lên đóng lại, nó có thể chạy lại — `finishOpening` bỏ qua). Không nhận chạm, không chiếm chỗ. Ghi bộ điều khiển
    /// vào `box` để hỏi "có bị phủ không".
    struct OpeningProbe: UIViewControllerRepresentable {
        let box: ProbeBox
        let onAppeared: () -> Void

        func makeUIViewController(context: Context) -> Controller {
            let controller = Controller()
            controller.onAppeared = onAppeared
            box.controller = controller
            return controller
        }

        func updateUIViewController(_ controller: Controller, context: Context) {
            controller.onAppeared = onAppeared
            box.controller = controller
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

    /// Nấc đang chờ vì sheet con phủ lên ⇒ hỏi lại mỗi `coverPollInterval` giây; hết phủ thì áp số đo đã giữ. Sheet đã
    /// đóng (đầu dò đã giải phóng) hoặc không còn chờ ⇒ thôi.
    static func waitUntilUncovered(_ fitting: Binding<FittedDetent>) {
        DispatchQueue.main.asyncAfter(deadline: .now() + FittedDetent.coverPollInterval) {
            let probe = fitting.wrappedValue.probe
            guard probe.controller != nil, fitting.wrappedValue.isDeferredByCover else { return }
            if probe.isCovered {
                waitUntilUncovered(fitting)
            } else {
                fitting.wrappedValue.resumeAfterCover()
            }
        }
    }

    /// Chiều cao tự nhiên của nội dung trong `ScrollView`.
    struct FittedContentHeightKey: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
    }

    /// Chiều cao vùng cuộn (khung của `ScrollView`). Key riêng: con của `ScrollView` cũng phát `FittedContentHeightKey`
    /// lên tới đó, dùng chung một key thì `onPreferenceChange` của vùng cuộn nhận lẫn số của nội dung.
    struct FittedViewportHeightKey: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
    }
}

extension View {
    /// Đo chiều cao của view này (`GeometryReader` nền + `PreferenceKey`) — dùng cho nấc vừa khít của màn Sửa từ. `minWidth`
    /// > 0 ⇒ lúc khung hẹp hơn thì báo 0 (bên nhận bỏ qua) — lượt bố cục tạm khi sheet vừa mở cho chiều cao sai.
    func dictEntryEditMeasuredHeight<Key: PreferenceKey>(
        _ key: Key.Type,
        minWidth: CGFloat = 0,
        perform action: @escaping (CGFloat) -> Void
    ) -> some View where Key.Value == CGFloat {
        background(
            GeometryReader { proxy in
                Color.clear.preference(key: key, value: proxy.size.width >= minWidth ? proxy.size.height : 0)
            }
        )
        .onPreferenceChange(key) { value in action(value) }
    }

    /// Bộ nấc của màn Sửa từ: có hàng phụ hoặc chế độ danh sách ⇒ nấc vừa khít + `.large` (`DictEntryEditSheet.FittedDetent`,
    /// chỉ đổi sau khi sheet trình bày xong — `OpeningProbe` + hẹn giờ dự phòng); từ điển `.medium` + `.large`. `isListMode`
    /// chỉ còn dùng khi `fits == false` (không xảy ra với danh sách).
    @ViewBuilder
    func dictEntryEditDetents(
        fits: Bool,
        isListMode: Bool,
        fitting: Binding<DictEntryEditSheet.FittedDetent>
    ) -> some View {
        if fits {
            // Đã mở xong thì thôi ghi (`viewDidAppear` chạy lại khi sheet / cover phủ lên đóng) — khỏi vẽ lại thừa.
            let finishOpening: () -> Void = {
                guard fitting.wrappedValue.isOpening else { return }
                fitting.wrappedValue.finishOpening()
                let probe = fitting.wrappedValue.probe
                if let action = probe.afterOpening {
                    probe.afterOpening = nil
                    action(fitting.wrappedValue.adjustedAtOpening)
                }
            }
            presentationDetents(fitting.wrappedValue.detents, selection: fitting.selection)
                .background(
                    DictEntryEditSheet.OpeningProbe(box: fitting.wrappedValue.probe, onAppeared: finishOpening)
                        .frame(width: 0, height: 0)
                        .accessibilityHidden(true)
                )
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + DictEntryEditSheet.FittedDetent.openingFallback) {
                        finishOpening()
                    }
                }
                // Giữ nấc suốt lúc bàn phím hiện; chỉ ghi `@State` khi trạng thái thật sự đổi. Đang bị sheet con phủ ⇒ bàn phím
                // là của sheet con: bỏ qua, khỏi vẽ lại màn bên dưới giữa lúc bàn phím trượt lên (ẩn thì vẫn nhận — trạng thái
                // không kẹt "đang hiện").
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                    guard !fitting.wrappedValue.probe.isCovered else { return }
                    if !fitting.wrappedValue.isKeyboardVisible { fitting.wrappedValue.setKeyboardVisible(true) }
                }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                    if fitting.wrappedValue.isKeyboardVisible { fitting.wrappedValue.setKeyboardVisible(false) }
                }
                .onChange(of: fitting.wrappedValue.selection) { _, detent in
                    // Nấc do chính bộ đo dời tới thì bỏ qua — khỏi ghi `@State`.
                    if detent != .height(fitting.wrappedValue.height) { fitting.wrappedValue.noteSelection(detent) }
                }
                .onChange(of: fitting.wrappedValue.isDeferredByCover) { _, deferred in
                    if deferred { DictEntryEditSheet.waitUntilUncovered(fitting) }
                }
        } else {
            presentationDetents(isListMode ? [.large] : Set<PresentationDetent>([.medium, .large]))
        }
    }
}
