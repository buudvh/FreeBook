import Foundation
import Observation
import SwiftUI

/// Video đang phát của bài diễn đàn / bài báo — mỗi lúc **một** video (1.3.1275; giữ cả bản phát từ 1.3.1276).
///
/// - Bấm ▶ video khác ⇒ video cũ dừng hẳn, khung của nó về poster.
/// - Khung tại chỗ tra bản phát theo `src` (`playback(for:)`): hàng bị `LazyVStack` gỡ rồi dựng lại (xoay màn, cuộn) vẫn
///   nhận lại đúng video đang phát.
/// - Đếm khung tại chỗ đang hiện theo `src`: khung cuối cùng của video khuất (cuộn đi, rời bài) mà video không ở toàn
///   màn ⇒ dừng hẳn. Thu về từ toàn màn mà không còn khung nào hiện (hàng đã bị gỡ lúc màn xoay ngang) ⇒ cũng dừng.
@MainActor
@Observable
final class RichInlinePlaybackCenter {
    static let shared = RichInlinePlaybackCenter()

    private(set) var active: RichVideoPlayback?
    /// Bài đang cuộn (`trackingRichInlineVideoScroll()`, iOS 18+; 1.3.1282) ⇒ đẩy thẳng vào bản phát để đóng băng số thời
    /// gian. Không quan sát: đổi cờ không làm view nào vẽ lại.
    @ObservationIgnored private(set) var isHostScrolling = false
    @ObservationIgnored private var visibleInlineCounts: [String: Int] = [:]
    @ObservationIgnored private var lastTopItemChange: (from: String?, at: TimeInterval)?
    // Chẩn đoán giật (1.3.1282): gộp tối đa một dòng log mỗi giây.
    @ObservationIgnored private var jitterHeightCount = 0
    @ObservationIgnored private var jitterHeightNet: CGFloat = 0
    @ObservationIgnored private var jitterIdleJumpCount = 0
    @ObservationIgnored private var jitterIdleJumpNet: CGFloat = 0
    @ObservationIgnored private var jitterWindowStart: TimeInterval = 0

    private init() {}

    func setHostScrolling(_ scrolling: Bool) {
        guard isHostScrolling != scrolling else { return }
        isHostScrolling = scrolling
        active?.setHostScrolling(scrolling)
    }

    /// Chẩn đoán giật cuộn (1.3.1282): bài / khối đầu màn hình đổi rồi quay về đúng cái cũ trong 1 giây lúc video tại chỗ
    /// đang phát ⇒ một dòng log (theo công tắc log, không ❌).
    func noteHostTopItemChanged(from old: String?, to new: String?) {
        let now = ProcessInfo.processInfo.systemUptime
        defer { lastTopItemChange = (old, now) }
        guard let active, !active.isStopped, !active.isFullscreen,
              let last = lastTopItemChange, last.from == new, now - last.at < 1 else { return }
        let ms = Int((now - last.at) * 1000)
        AppLogger.shared.log("🎞️ [RichVideo] Đầu màn hình nhảy ngược \(old ?? "-") → \(new ?? "-") sau \(ms) ms khi video tại chỗ đang phát (cuộn: \(isHostScrolling))")
    }

    /// Chiều cao nội dung của bài đổi (> 2 pt) lúc video tại chỗ đang phát — hàng tự đổi cỡ giữa lúc cuộn.
    func noteHostContentHeightChanged(from old: CGFloat, to new: CGFloat) {
        guard isPlayingInline, abs(new - old) > 2 else { return }
        jitterHeightCount += 1
        jitterHeightNet += new - old
        logJitterIfDue()
    }

    /// Vị trí cuộn nhảy (> 20 pt) khi không ai cuộn (pha nghỉ) lúc video tại chỗ đang phát.
    func noteHostOffsetChanged(from old: CGFloat, to new: CGFloat) {
        guard isPlayingInline, !isHostScrolling, abs(new - old) > 20 else { return }
        jitterIdleJumpCount += 1
        jitterIdleJumpNet += new - old
        logJitterIfDue()
    }

    private var isPlayingInline: Bool {
        guard let active else { return false }
        return active.isPlaying && !active.isFullscreen && !active.isStopped
    }

    private func logJitterIfDue() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - jitterWindowStart >= 1 else { return }
        AppLogger.shared.log("🎞️ [RichVideo] Video tại chỗ đang phát: cao nội dung đổi \(jitterHeightCount) lần (\(Int(jitterHeightNet)) pt), vị trí nhảy lúc không cuộn \(jitterIdleJumpCount) lần (\(Int(jitterIdleJumpNet)) pt), cuộn: \(isHostScrolling)")
        jitterHeightCount = 0
        jitterHeightNet = 0
        jitterIdleJumpCount = 0
        jitterIdleJumpNet = 0
        jitterWindowStart = now
    }

    /// Bản phát đang chạy của `src`; `nil` khi video khác đang phát hoặc chưa phát.
    func playback(for src: String) -> RichVideoPlayback? {
        guard let active, active.src == src, !active.isStopped else { return nil }
        return active
    }

    func activate(_ playback: RichVideoPlayback) {
        guard active !== playback else { return }
        active?.stop()
        active = playback
        playback.setHostScrolling(isHostScrolling)
    }

    func noteInlineAppeared(src: String) {
        visibleInlineCounts[src, default: 0] += 1
    }

    func noteInlineDisappeared(src: String) {
        let count = max(0, (visibleInlineCounts[src] ?? 0) - 1)
        visibleInlineCounts[src] = count == 0 ? nil : count
        guard count == 0, let playback = playback(for: src), !playback.isFullscreen else { return }
        release(playback)
    }

    /// Thu về từ toàn màn: hàng của video có thể vừa bị gỡ lúc màn nằm ngang ⇒ chờ màn xoay về dựng lại hàng rồi mới xét.
    func releaseIfNoInlineView(_ playback: RichVideoPlayback) {
        guard active === playback, !playback.isFullscreen, (visibleInlineCounts[playback.src] ?? 0) == 0 else { return }
        release(playback)
    }

    private func release(_ playback: RichVideoPlayback) {
        playback.stop()
        if active === playback { active = nil }
    }
}

extension View {
    /// Gắn lên `ScrollView` của bài có video phát tại chỗ: báo `RichInlinePlaybackCenter` lúc bắt đầu / thôi cuộn
    /// (`onScrollPhaseChange`, iOS 18+; iOS 17 không báo — số thời gian chỉ đóng băng khi điều khiển ẩn). Rời màn ⇒ coi như
    /// thôi cuộn, kẻo cờ kẹt bật.
    @MainActor
    @ViewBuilder
    func trackingRichInlineVideoScroll() -> some View {
        if #available(iOS 18.0, *) {
            onScrollPhaseChange { _, phase in
                RichInlinePlaybackCenter.shared.setHostScrolling(phase.isScrolling)
            }
            .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentSize.height }) { old, new in
                RichInlinePlaybackCenter.shared.noteHostContentHeightChanged(from: old, to: new)
            }
            .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y }) { old, new in
                RichInlinePlaybackCenter.shared.noteHostOffsetChanged(from: old, to: new)
            }
            .onDisappear { RichInlinePlaybackCenter.shared.setHostScrolling(false) }
        } else {
            self
        }
    }
}
