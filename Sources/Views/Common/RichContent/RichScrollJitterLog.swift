import CoreGraphics
import Foundation

/// Chẩn đoán "bài tự nhảy" ở màn đọc diễn đàn / tin tức (theo công tắc log, không ❌; gộp tối đa một dòng mỗi giây).
/// Có từ 1.3.1283 (trong `RichInlinePlaybackCenter`), tách riêng và chia rõ nguồn ở 1.3.1296 (anh Bửu: "bấm xem video
/// scroll bị chạy bậy, đã fix 1 lần rồi nhưng không thành công" — log cũ chỉ nói "cao nội dung đổi", không nói do đâu):
///
/// - chiều cao nội dung đổi (> 2 pt) **lúc đứng yên** / **lúc cuộn** — nguồn: `trackingRichInlineVideoScroll()`;
/// - ảnh về sau ô chờ 180pt (chưa biết cỡ ⇒ hàng đổi cao) — `RichRemoteImage`;
/// - lần giữ khung video đang phát đứng yên (`RichInlineVideoAnchor`) và số pt đã bù; lần bỏ qua theo lý do (khuất, đã có
///   bù một phần, lệch quá lớn — 1.3.1297);
/// - vị trí cuộn nhảy (> 20 pt) lúc đứng yên, **trừ** lần bù của chính bộ giữ khung.
///
/// Có video tại chỗ đang phát trong khoảng ⇒ ghi mọi số; không phát ⇒ chỉ ghi khi bài đổi cao lúc đứng yên (mốc so sánh).
@MainActor
final class RichScrollJitterLog {
    static let shared = RichScrollJitterLog()

    private struct Counter {
        var count = 0
        var net: CGFloat = 0

        mutating func add(_ delta: CGFloat) {
            count += 1
            net += delta
        }

        var text: String { "\(count) lần (\(Int(net)) pt)" }
    }

    private var idleHeight = Counter()
    private var scrollingHeight = Counter()
    private var idleJumps = Counter()
    private var anchorFixes = Counter()
    private var resizedImages = 0
    private var skippedOffscreen = 0
    private var skippedPartly = 0
    private var skippedTooLarge = 0
    private var sawInlinePlayback = false
    /// Phần bù vừa đặt của bộ giữ khung — lần nhảy vị trí khớp số này không tính là "nhảy".
    private var pendingAnchorShift: CGFloat?
    private var windowStart: TimeInterval = 0

    private init() {}

    func noteHostContentHeightChanged(from old: CGFloat, to new: CGFloat) {
        guard abs(new - old) > 2 else { return }
        if RichInlinePlaybackCenter.shared.isHostScrolling {
            scrollingHeight.add(new - old)
        } else {
            idleHeight.add(new - old)
        }
        logIfDue()
    }

    func noteHostOffsetChanged(from old: CGFloat, to new: CGFloat) {
        let delta = new - old
        if let pending = pendingAnchorShift, abs(delta - pending) < 1 {
            pendingAnchorShift = nil
            return
        }
        guard !RichInlinePlaybackCenter.shared.isHostScrolling, abs(delta) > 20 else { return }
        idleJumps.add(delta)
        logIfDue()
    }

    func noteImageResizedPlaceholder() {
        resizedImages += 1
    }

    func noteAnchorCompensated(_ shift: CGFloat) {
        pendingAnchorShift = shift
        anchorFixes.add(shift)
        logIfDue()
    }

    func noteAnchorSkipped(_ reason: RichInlineVideoAnchor.SkipReason) {
        switch reason {
        case .offscreen: skippedOffscreen += 1
        case .partlyCompensated: skippedPartly += 1
        case .tooLarge: skippedTooLarge += 1
        }
        logIfDue()
    }

    private func logIfDue() {
        if RichInlinePlaybackCenter.shared.isPlayingInline { sawInlinePlayback = true }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - windowStart >= 1 else { return }
        if sawInlinePlayback || idleHeight.count > 0 {
            let state = sawInlinePlayback ? "Video tại chỗ đang phát" : "Không phát video"
            AppLogger.shared.log("🎞️ [RichVideo] \(state): cao nội dung đổi lúc đứng yên \(idleHeight.text), lúc cuộn \(scrollingHeight.text); ảnh về sau ô chờ 180pt \(resizedImages); giữ khung video đứng yên \(anchorFixes.text), bỏ qua vì khuất \(skippedOffscreen) / đã có bù \(skippedPartly) / lệch quá lớn \(skippedTooLarge); vị trí nhảy lúc đứng yên \(idleJumps.text)")
        }
        idleHeight = Counter()
        scrollingHeight = Counter()
        idleJumps = Counter()
        anchorFixes = Counter()
        resizedImages = 0
        skippedOffscreen = 0
        skippedPartly = 0
        skippedTooLarge = 0
        sawInlinePlayback = RichInlinePlaybackCenter.shared.isPlayingInline
        windowStart = now
    }
}
