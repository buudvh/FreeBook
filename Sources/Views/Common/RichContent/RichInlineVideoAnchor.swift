import SwiftUI
import UIKit

/// Giữ khung video **đang phát tại chỗ** đứng yên trên màn khi nội dung phía trên nó đổi cỡ (1.3.1296, anh Bửu: "bấm xem video
/// scroll bị chạy bậy, đã fix 1 lần rồi nhưng không thành công") — kiểu "scroll anchoring" của trình duyệt. Mỗi khung tại chỗ
/// giữ một bản (`RichInlineVideoView`).
///
/// - Vì sao: `scrollPosition(id:)` của màn chỉ giữ **đầu bài** đầu màn hình đứng yên. Một bài diễn đàn là một hàng dài (chữ,
///   nhiều ảnh, video); ảnh phía trên video trong cùng bài tải xong (ô chờ 180pt ⇒ ảnh thật cao ~600pt) thì đầu bài vẫn đứng
///   yên còn video bị đẩy xuống. Log 1.3.1295 của anh: lúc video phát, chiều cao bài đổi liên tục khi không ai cuộn (mỗi lần
///   ~+440pt) mà vị trí cuộn không đổi — đúng kiểu này.
/// - Cách: mỗi lần bố cục đổi, khung đo vị trí của mình trong nội dung (`contentSpace`, màn khai bằng
///   `richInlineVideoContent()`) và trên màn (`.scrollView`). Vị trí trong nội dung đổi (thứ phía trên đổi cỡ) **và** vị trí
///   trên màn đổi theo (chưa ai bù) ⇒ cộng phần lệch trên màn vào `contentOffset` của `UIScrollView` ⇒ video về chỗ cũ.
///   `scrollPosition` đã tự bù (thứ đổi cỡ nằm trên bài đầu màn hình) ⇒ vị trí trên màn không đổi ⇒ không bù thêm.
/// - Không bù: ngón tay đang chạm / kéo, đang trôi quán tính hoặc cuộn có hiệu ứng (`isHostScrolling`), bề ngang đổi (xoay
///   màn — cả bài dàn lại), mẫu đầu sau khi khung hiện. Cuộn bằng code (`scrollTo`, theo câu TTS) chỉ đổi vị trí trên màn
///   ⇒ không bị cản. iOS 17 không có (`onGeometryChange` — theo quy ước repo coi là iOS 18+).
/// - Ba chốt (1.3.1297) — bỏ qua và ghi lý do vào `RichScrollJitterLog`:
///   1. khung **khuất** ở mẫu trước (bài dài: video cuộn khỏi màn vẫn phát vì hàng chưa bị gỡ) — bù lúc đó là kéo chỗ người
///      đọc đang đọc;
///   2. có ai đó đã bù một phần (lệch trên màn ≠ lệch trong nội dung — `scrollPosition` bù ở lượt khác);
///   3. lệch quá 2 × cao màn — đó là `LazyVStack` ước lại cao hàng (log 1.3.1295 có lần −27147 pt), không phải ảnh về.
/// - Mỗi lần bù ⇒ `RichScrollJitterLog` (log `🎞️ [RichVideo] … giữ khung video đứng yên N lần`).
@MainActor
final class RichInlineVideoAnchor {
    static let contentSpace = "richInlineVideoContent"

    struct Sample: Equatable {
        var contentY: CGFloat
        var screenY: CGFloat
        var width: CGFloat
        var height: CGFloat
    }

    enum SkipReason {
        case offscreen
        case partlyCompensated
        case tooLarge
    }

    /// Chốt an toàn: bù quá `burstLimit` lần trong một giây (có thứ giành vị trí cuộn với bộ giữ) ⇒ thôi bù tới lần khung
    /// hiện lại, ghi một dòng log.
    private static let burstLimit = 8

    weak var scrollView: UIScrollView?
    private var last: Sample?
    private var burst: (start: TimeInterval, count: Int) = (0, 0)
    private var isSuspended = false

    func reset() {
        last = nil
        burst = (0, 0)
        isSuspended = false
    }

    func update(_ sample: Sample) {
        defer { last = sample }
        guard !isSuspended, let previous = last, abs(sample.width - previous.width) < 0.5 else { return }
        let contentShift = sample.contentY - previous.contentY
        let screenShift = sample.screenY - previous.screenY
        guard abs(contentShift) > 0.5, abs(screenShift) > 0.5, let scrollView,
              !scrollView.isTracking, !scrollView.isDecelerating,
              !RichInlinePlaybackCenter.shared.isHostScrolling else { return }
        let viewport = scrollView.bounds.height
        if let reason = skipReason(previous: previous, contentShift: contentShift, screenShift: screenShift, viewport: viewport) {
            RichScrollJitterLog.shared.noteAnchorSkipped(reason)
            return
        }
        let inset = scrollView.adjustedContentInset
        let minY = -inset.top
        // `contentSize` có thể chưa kịp tính phần vừa nở ⇒ cộng trước phần lệch trong nội dung.
        let maxY = max(minY, scrollView.contentSize.height + max(contentShift, 0) + inset.bottom - scrollView.bounds.height)
        let current = scrollView.contentOffset.y
        let target = min(max(current + screenShift, minY), maxY)
        guard abs(target - current) > 0.5 else { return }
        guard allowsCompensation() else { return }
        scrollView.setContentOffset(CGPoint(x: scrollView.contentOffset.x, y: target), animated: false)
        RichScrollJitterLog.shared.noteAnchorCompensated(target - current)
    }

    private func skipReason(previous: Sample, contentShift: CGFloat, screenShift: CGFloat, viewport: CGFloat) -> SkipReason? {
        if previous.screenY >= viewport || previous.screenY + previous.height <= 0 { return .offscreen }
        if abs(screenShift - contentShift) >= 1 { return .partlyCompensated }
        if abs(contentShift) > 2 * viewport { return .tooLarge }
        return nil
    }

    private func allowsCompensation() -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        if now - burst.start >= 1 { burst = (now, 0) }
        burst.count += 1
        guard burst.count > Self.burstLimit else { return true }
        isSuspended = true
        AppLogger.shared.log("🎞️ [RichVideo] Giữ khung video đứng yên: quá \(Self.burstLimit) lần trong 1 giây ⇒ thôi giữ tới lần khung hiện lại")
        return false
    }

    // MARK: - Môi trường

    struct AnchoringKey: EnvironmentKey {
        static let defaultValue = false
    }

    // MARK: - Tìm UIScrollView

    /// View UIKit trong suốt, không nhận chạm, gắn làm `.background` của khung: vào cửa sổ ⇒ tìm `UIScrollView` cha.
    struct ScrollViewLocator: UIViewRepresentable {
        let anchor: RichInlineVideoAnchor

        func makeUIView(context: Context) -> ProbeView {
            let view = ProbeView()
            view.isUserInteractionEnabled = false
            view.backgroundColor = .clear
            view.isAccessibilityElement = false
            view.anchor = anchor
            return view
        }

        func updateUIView(_ uiView: ProbeView, context: Context) {
            uiView.anchor = anchor
            if anchor.scrollView == nil { anchor.scrollView = uiView.parentScrollView }
        }

        final class ProbeView: UIView {
            weak var anchor: RichInlineVideoAnchor?

            override func didMoveToWindow() {
                super.didMoveToWindow()
                guard window != nil else { return }
                anchor?.scrollView = parentScrollView
            }
        }
    }
}

extension EnvironmentValues {
    /// Màn đã khai hệ toạ độ nội dung (`richInlineVideoContent()`) ⇒ khung tại chỗ được giữ đứng yên.
    var richInlineVideoAnchoring: Bool {
        get { self[RichInlineVideoAnchor.AnchoringKey.self] }
        set { self[RichInlineVideoAnchor.AnchoringKey.self] = newValue }
    }
}

extension View {
    /// Gắn lên **nội dung bên trong** `ScrollView` của màn có video phát tại chỗ (diễn đàn, bài báo): khai hệ toạ độ nội dung
    /// cho `RichInlineVideoAnchor`. Màn không gắn ⇒ khung tại chỗ không tự bù vị trí cuộn.
    func richInlineVideoContent() -> some View {
        coordinateSpace(.named(RichInlineVideoAnchor.contentSpace))
            .environment(\.richInlineVideoAnchoring, true)
    }

    /// Gắn lên khung **đang phát** tại chỗ (`RichInlineVideoView.player`): đo vị trí mỗi lần bố cục đổi, giữ khung đứng yên.
    @MainActor
    @ViewBuilder
    func richInlineVideoAnchored(_ anchor: RichInlineVideoAnchor, enabled: Bool) -> some View {
        if #available(iOS 18.0, *) {
            if enabled {
                background(RichInlineVideoAnchor.ScrollViewLocator(anchor: anchor))
                    .onGeometryChange(for: RichInlineVideoAnchor.Sample.self) { proxy in
                        let content = proxy.frame(in: .named(RichInlineVideoAnchor.contentSpace))
                        return RichInlineVideoAnchor.Sample(
                            contentY: content.minY,
                            screenY: proxy.frame(in: .scrollView).minY,
                            width: content.width,
                            height: content.height
                        )
                    } action: { (sample: RichInlineVideoAnchor.Sample) in
                        anchor.update(sample)
                    }
                    .onAppear { anchor.reset() }
                    .onDisappear { anchor.reset() }
            } else {
                self
            }
        } else {
            self
        }
    }
}
