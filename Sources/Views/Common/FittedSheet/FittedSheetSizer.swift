import SwiftUI
import UIKit

/// **Cơ chế chuẩn duy nhất của sheet cao vừa nội dung** (1.3.1191, anh Bửu: "quá nhiều cơ chế 'sheet cao vừa nội dung' thì
/// chuẩn hoá lại 1 cơ chế chuẩn nhất là được") — trạng thái + luật chọn nấc, một `@State` của sheet. Trước đó app có bốn
/// cách riêng (`FittedSheetDetentModifier`, `FittedScrollSheetModifier`, `GeometryReader` tự dựng ở sheet hub / đĩa nghe /
/// sheet "+" / "đang đọc chương này", `DictEntryEditSheet.FittedDetent`), mỗi cách một phần luật, và hầu hết **giật ở lần mở
/// đầu** (mở ở `.medium` / nấc tạm rồi nhảy sang nấc đo).
///
/// Luật (lấy từ bộ của màn Sửa từ — bộ đã qua nhiều lần sửa nhất, 1.3.1114–1189):
/// - **Nấc lúc mở = chiều cao đã nhớ của chính sheet** (`SheetHeightMemory`, qua các lần mở app) ⇒ chỉ lần mở đầu tiên trên máy
///   mới mở ở nấc tạm (`fallbackHeight` / `fallbackDetent`) rồi đổi.
/// - **Không đổi nấc lúc sheet còn trượt lên** (1.3.1171): số đo chỉ ghi lại, áp một lần khi trình bày xong (`ProbeBox` +
///   `FittedSheetOpeningProbe` — `viewDidAppear`; dự phòng `openingFallback` giây).
/// - **Theo nội dung cả hai chiều** (1.3.1169): cao lên ⇒ nâng ngay, thấp đi ≥ `lowerThreshold` ⇒ hạ (gõ chữ không làm rung).
/// - **Giữ nấc suốt lúc bàn phím hiện** (1.3.1172) và **lúc có sheet / hộp thoại con phủ lên** (1.3.1176) — áp khi bàn phím ẩn
///   / sheet con đóng.
/// - Người dùng kéo sang nấc khác (`.large`) thì không bị kéo về.
///
/// Hai cách cấp số đo: **tổng chiều cao** (`record(total:)` — đầu dò UIKit `FittedScrollSheetProbe` của `.fittedSheet(_:)`,
/// cách chuẩn cho mọi sheet mới) hoặc **phần đầu + nội dung** (`recordViewport` / `recordContent` — riêng màn Sửa từ, giữ
/// đúng chiều cao cũ của nó: đầu dò UIKit tính thêm vùng vạch home ~34 pt mà anh Bửu từng chê màn đó cao).
/// Log `📐 [FitSheet] <khoá>: …` (tối đa `maxLogLines` dòng mỗi lần mở).
struct FittedSheetSizer {
    /// Phần đầu đo được ngoài khoảng này ⇒ `fallbackHeader` (cách phần đầu + nội dung).
    static let headerRange: ClosedRange<CGFloat> = 44...110
    static let fallbackHeader: CGFloat = 56
    /// Nội dung đo lúc khung hẹp hơn chừng này (lượt bố cục tạm khi sheet vừa mở) không dùng.
    static let minContentWidth: CGFloat = 240
    /// Hạ nấc chỉ khi nội dung thấp đi ít nhất chừng này.
    static let lowerThreshold: CGFloat = 8
    /// Nấc thấp nhất (số đo hỏng không làm sheet tí hon).
    static let minimumHeight: CGFloat = 120
    static let maxLogLines = 8
    /// Sheet trượt lên mất ~0,4 s; đầu dò không báo thì sau chừng này giây coi như đã mở xong.
    static let openingFallback: TimeInterval = 0.8
    /// Đang chờ sheet con đóng ⇒ hỏi lại sau chừng này giây.
    static let coverPollInterval: TimeInterval = 0.4
    /// Nấc vừa đổi lúc mở xong ⇒ việc chờ mở xong (focus ô nhập) đợi thêm chừng này (sheet co / giãn xong).
    static let focusDelayAfterFit: TimeInterval = 0.35
    /// Đổi nấc sau khi mở (lần đầu trên máy, nội dung đổi, bàn phím ẩn…) co / giãn **mượt** thay vì nhảy cụt (1.3.1191, anh
    /// Bửu: "trượt lên rồi giật một cái tới chiều cao chính xác nhìn khó chịu") — mọi chỗ gọi đổi số đo / mốc bọc trong
    /// `withAnimation(fitAnimation)`.
    static let fitAnimation = Animation.easeInOut(duration: 0.25)

    /// Khoá nhớ chiều cao + nhãn log.
    let key: String
    private let allowsLarge: Bool
    private let fallbackDetent: PresentationDetent
    /// Nấc lúc mở khi biết số (đã nhớ, hoặc `fallbackHeight`) — cách phần đầu + nội dung cần số này.
    private let openHeight: CGFloat?
    /// Nấc vừa khít đang dùng; `nil` = chưa có (đang ở `fallbackDetent`).
    private(set) var height: CGFloat?
    var selection: PresentationDetent
    private var header: CGFloat?
    private var openViewport: CGFloat = 0
    private var contentHeight: CGFloat = 0
    private var reportedTotal: CGFloat = 0
    private var hasFitted = false
    private var logLines = 0
    /// Sheet còn đang trượt lên ⇒ chỉ ghi số đo.
    private(set) var isOpening = true
    /// Bàn phím đang hiện ⇒ chỉ ghi số đo.
    private(set) var isKeyboardVisible = false
    private var hasLoggedKeyboardHold = false
    /// Cần đổi nấc mà sheet đang bị phủ ⇒ chờ (`resumeAfterCover`).
    private(set) var isDeferredByCover = false
    /// Lúc mở xong nấc có đổi không.
    private(set) var adjustedAtOpening = false
    /// Bộ điều khiển của đầu dò — hỏi "đang bị phủ / đang đóng" (tham chiếu ⇒ mọi bản sao dùng chung).
    let probe = ProbeBox()

    /// `fallbackHeight` (số) ưu tiên hơn `fallbackDetent` khi chưa có chiều cao đã nhớ. `allowsLarge` ⇒ kèm nấc `.large`.
    init(key: String, fallbackHeight: CGFloat? = nil, fallbackDetent: PresentationDetent = .medium, allowsLarge: Bool = true) {
        self.key = key
        self.allowsLarge = allowsLarge
        self.fallbackDetent = fallbackDetent
        let start = SheetHeightMemory.height(for: key) ?? fallbackHeight
        openHeight = start
        height = start
        selection = start.map { .height($0) } ?? fallbackDetent
    }

    private var currentDetent: PresentationDetent { height.map { .height($0) } ?? fallbackDetent }

    var detents: Set<PresentationDetent> {
        allowsLarge ? [currentDetent, .large] : [currentDetent]
    }

    /// Cách phần đầu + nội dung: chưa có số đo vùng cuộn đầu tiên.
    var needsViewport: Bool { header == nil }

    // MARK: - Số đo

    /// Tổng chiều cao sheet cần (đầu dò UIKit).
    mutating func record(total: CGFloat) {
        guard total > 0 else { return }
        reportedTotal = total
        refit()
    }

    /// Số đo vùng cuộn **đầu tiên** ⇒ phần đầu = nấc lúc mở − vùng cuộn (một lần rồi giữ).
    mutating func recordViewport(_ viewport: CGFloat) {
        guard header == nil, viewport > 0 else { return }
        openViewport = viewport
        let measured = (openHeight ?? 0) - viewport
        header = Self.headerRange.contains(measured) ? measured : Self.fallbackHeader
        refit()
    }

    /// Chiều cao tự nhiên của nội dung trong vùng cuộn.
    mutating func recordContent(_ content: CGFloat) {
        guard content > 0 else { return }
        contentHeight = content
        refit()
    }

    private var measuredTotal: CGFloat? {
        if let header, contentHeight > 0 { return header + contentHeight }
        return reportedTotal > 0 ? reportedTotal : nil
    }

    // MARK: - Mốc

    /// Sheet đã trình bày xong ⇒ áp số đo mới nhất. Gọi lại nhiều lần vô hại.
    mutating func finishOpening() {
        guard isOpening else { return }
        isOpening = false
        let before = height
        refit(note: " (sau khi mở xong)")
        adjustedAtOpening = height != before
    }

    /// `keyboardWillShow` / `keyboardWillHide`. Ẩn ⇒ áp số đo đã giữ.
    mutating func setKeyboardVisible(_ visible: Bool) {
        guard visible != isKeyboardVisible else { return }
        isKeyboardVisible = visible
        if visible {
            hasLoggedKeyboardHold = false
        } else {
            refit(note: " (sau khi bàn phím ẩn)")
        }
    }

    /// Sheet con đã đóng ⇒ áp số đo đã giữ.
    mutating func resumeAfterCover() {
        guard isDeferredByCover else { return }
        isDeferredByCover = false
        refit(note: " (sau khi sheet con đóng)")
    }

    /// Nấc đang chọn đổi khác nấc vừa khít ⇒ do người dùng kéo / hệ thống — ghi log.
    mutating func noteSelection(_ detent: PresentationDetent) {
        guard detent != currentDetent else { return }
        log("Nấc đang chọn đổi từ ngoài (kéo tay / hệ thống) ⇒ \(detent == .large ? "toàn màn" : "nấc khác")"
            + (isKeyboardVisible ? " · bàn phím đang hiện" : ""))
    }

    private mutating func refit(note: String = "") {
        guard !isOpening, let measured = measuredTotal else { return }
        let target = max(measured.rounded(.up), Self.minimumHeight)
        let delta = target - (height ?? 0)
        let shouldApply = height == nil || (hasFitted ? (delta > 0.5 || delta <= -Self.lowerThreshold) : abs(delta) > 0.5)
        if isKeyboardVisible {
            if (shouldApply || !hasFitted) && !hasLoggedKeyboardHold {
                hasLoggedKeyboardHold = true
                log("Bàn phím đang hiện — giữ nấc, chờ bàn phím ẩn (nội dung cần \(Int(target)))")
            }
            return
        }
        if (shouldApply || !hasFitted) && probe.isCovered {
            if !isDeferredByCover {
                isDeferredByCover = true
                log("Có sheet con phủ lên — giữ nấc, chờ sheet con đóng (nội dung cần \(Int(target)))")
            }
            return
        }
        isDeferredByCover = false
        if shouldApply {
            let detail = header.map { " · phần đầu \(Int($0)) · nội dung \(Int(contentHeight))" } ?? ""
            log("Nấc vừa khít \(hasFitted ? "đổi" : "lần đầu")\(note): \(height.map { "\(Int($0))" } ?? "tạm") ⇒ "
                + "\(Int(target))\(detail)")
            let follows = selection == currentDetent
            height = target
            if follows { selection = .height(target) }
        }
        hasFitted = true
        if let height { SheetHeightMemory.remember(height, for: key) }
    }

    private mutating func log(_ message: String) {
        guard logLines < Self.maxLogLines else { return }
        logLines += 1
        AppLogger.shared.log("📐 [FitSheet] \(key): " + message)
    }

    /// Giữ bộ điều khiển của `FittedSheetOpeningProbe` (yếu) để hỏi sheet chứa nó có đang trình bày sheet / hộp thoại khác
    /// không, có đang đóng không. Mọi lời gọi ở main.
    final class ProbeBox: @unchecked Sendable {
        weak var controller: UIViewController?
        /// Việc chờ sheet mở xong + khớp nấc (vd focus ô chữ gốc của màn Thêm); nhận "nấc vừa đổi". Chạy một lần rồi xoá.
        var afterOpening: ((Bool) -> Void)?

        /// `true` ⇒ sheet chứa đầu dò đang trình bày sheet / alert khác.
        var isCovered: Bool {
            MainActor.assumeIsolated {
                guard var root = controller else { return false }
                while let parent = root.parent { root = parent }
                return root.presentedViewController != nil
            }
        }

        /// `true` ⇒ sheet chứa đầu dò đang đóng.
        var isDismissing: Bool {
            MainActor.assumeIsolated {
                guard var root = controller else { return false }
                while let parent = root.parent { root = parent }
                return root.isBeingDismissed
            }
        }
    }
}
