import Foundation
import Observation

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
    @ObservationIgnored private var visibleInlineCounts: [String: Int] = [:]

    private init() {}

    /// Bản phát đang chạy của `src`; `nil` khi video khác đang phát hoặc chưa phát.
    func playback(for src: String) -> RichVideoPlayback? {
        guard let active, active.src == src, !active.isStopped else { return nil }
        return active
    }

    func activate(_ playback: RichVideoPlayback) {
        guard active !== playback else { return }
        active?.stop()
        active = playback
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
