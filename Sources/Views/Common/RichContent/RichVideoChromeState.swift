import Observation
import UIKit

/// Trạng thái lớp điều khiển của video bài diễn đàn / bài báo (khung tại chỗ và toàn màn, mỗi khung một bản): ẩn / hiện
/// điều khiển, kéo thanh tua, phản hồi cử chỉ. Luật chép theo `VideoPlayerController` của trình phát phim (1.3.1276, anh
/// Bửu: "Phát video full thì cho giống trình phát video ngang vậy"): tự ẩn sau 4 giây khi đang phát, chạm đúp lùi / tới
/// 10 giây cộng dồn, vuốt ngang tua có xem trước (hết bề ngang = 90 giây), vuốt dọc trái độ sáng / phải âm lượng, nhấn
/// giữ 2×.
@MainActor
@Observable
final class RichVideoChromeState {
    var controlsVisible = true
    /// Giây đang kéo tới (thanh tua / vuốt ngang); `nil` = không kéo.
    private(set) var scrubSeconds: Double?
    private(set) var feedback: VideoPlayerController.Feedback?

    @ObservationIgnored private var autoHideTask: Task<Void, Never>?
    @ObservationIgnored private var feedbackTask: Task<Void, Never>?
    @ObservationIgnored private var scrubOrigin: Double = 0
    @ObservationIgnored private var tapStreak: (forward: Bool, until: TimeInterval, seconds: Int)?

    // MARK: - Ẩn / hiện

    func showControls(_ playback: RichVideoPlayback) {
        controlsVisible = true
        scheduleAutoHide(playback)
    }

    func toggleControls(_ playback: RichVideoPlayback) {
        if controlsVisible {
            autoHideTask?.cancel()
            controlsVisible = false
        } else {
            showControls(playback)
        }
    }

    func scheduleAutoHide(_ playback: RichVideoPlayback) {
        autoHideTask?.cancel()
        autoHideTask = Task { [weak self, weak playback] in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled, let self, let playback else { return }
            guard playback.isPlaying, self.scrubSeconds == nil else { return }
            self.controlsVisible = false
        }
    }

    func cancelTimers() {
        autoHideTask?.cancel()
        feedbackTask?.cancel()
    }

    // MARK: - Thanh tua

    func beginScrub(_ playback: RichVideoPlayback) {
        guard playback.hasDuration else { return }
        autoHideTask?.cancel()
        scrubSeconds = playback.playheadSeconds
    }

    func updateScrub(fraction: Double, _ playback: RichVideoPlayback) {
        guard scrubSeconds != nil, playback.hasDuration else { return }
        scrubSeconds = clamped(fraction * playback.durationSeconds, playback)
    }

    func endScrub(_ playback: RichVideoPlayback) {
        guard let target = scrubSeconds else { return }
        scrubSeconds = nil
        playback.seek(to: target)
        scheduleAutoHide(playback)
    }

    // MARK: - Cử chỉ (toàn màn — `VideoGestureLayer`)

    func handleSingleTap(side: VideoGestureView.Side, _ playback: RichVideoPlayback) {
        if continueTapStreak(side: side, playback) { return }
        toggleControls(playback)
    }

    func handleDoubleTap(side: VideoGestureView.Side, _ playback: RichVideoPlayback) {
        guard playback.hasDuration else { return }
        let forward = side == .trailing
        let now = ProcessInfo.processInfo.systemUptime
        var seconds = 10
        if let streak = tapStreak, streak.forward == forward, now < streak.until {
            seconds = streak.seconds + 10
        }
        tapStreak = (forward: forward, until: now + 0.9, seconds: seconds)
        playback.seek(by: forward ? 10 : -10)
        showFeedback(.doubleTap(forward: forward, seconds: seconds), duration: 0.9)
    }

    func handlePanBegan(_ kind: VideoGestureView.PanKind, _ playback: RichVideoPlayback) {
        autoHideTask?.cancel()
        controlsVisible = false
        if kind == .volume, playback.isMuted {
            playback.setMuted(false)
        }
        guard kind == .seek, playback.hasDuration else { return }
        scrubOrigin = playback.playheadSeconds
        scrubSeconds = scrubOrigin
    }

    func handlePanChanged(_ kind: VideoGestureView.PanKind, value: CGFloat, _ playback: RichVideoPlayback) {
        switch kind {
        case .seek:
            guard scrubSeconds != nil else { return }
            let span = playback.hasDuration ? min(90, playback.durationSeconds) : 90
            let target = clamped(scrubOrigin + Double(value) * span, playback)
            scrubSeconds = target
            showFeedback(.seek(target: target, delta: target - scrubOrigin), duration: nil)
        case .brightness:
            showFeedback(.brightness(Double(value)), duration: 0.8)
        case .volume:
            showFeedback(.volume(Double(value)), duration: 0.8)
        case .dismiss:
            break
        }
    }

    func handlePanEnded(_ kind: VideoGestureView.PanKind, _ playback: RichVideoPlayback) {
        guard kind == .seek, let target = scrubSeconds else { return }
        scrubSeconds = nil
        playback.seek(to: target)
        showFeedback(feedback ?? .seek(target: target, delta: 0), duration: 0.5)
    }

    func handleLongPress(_ active: Bool, _ playback: RichVideoPlayback) {
        if active {
            guard playback.isPlaying else { return }
            playback.setTemporaryBoost(true)
            showFeedback(.boost, duration: nil)
        } else {
            playback.setTemporaryBoost(false)
            if feedback == .boost { feedback = nil }
        }
    }

    // MARK: - Nội bộ

    private func continueTapStreak(side: VideoGestureView.Side, _ playback: RichVideoPlayback) -> Bool {
        guard let streak = tapStreak,
              ProcessInfo.processInfo.systemUptime < streak.until,
              streak.forward == (side == .trailing) else { return false }
        handleDoubleTap(side: side, playback)
        return true
    }

    private func showFeedback(_ newValue: VideoPlayerController.Feedback, duration: Double?) {
        feedback = newValue
        feedbackTask?.cancel()
        guard let duration else { return }
        feedbackTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.feedback = nil
        }
    }

    private func clamped(_ seconds: Double, _ playback: RichVideoPlayback) -> Double {
        let upper = playback.hasDuration ? playback.durationSeconds : max(seconds, 0)
        return min(max(0, seconds), upper)
    }
}
