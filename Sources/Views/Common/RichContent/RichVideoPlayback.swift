import AVFoundation
import Observation

/// Một video `<video>` của bài diễn đàn / bài báo đang phát (1.3.1276): **một** `AVPlayer` dùng chung cho khung phát tại chỗ
/// (`RichInlineVideoView`) và màn toàn màn (`RichFullscreenVideoView`) ⇒ phóng to / thu về phát tiếp, không tải lại.
/// Giữ bởi `RichInlinePlaybackCenter` (mỗi lúc một video), không đi qua `VideoPlaybackSession` của trình phát phim: không
/// ghi Lịch sử, không vào hub, không giành màn khoá.
///
/// Mỗi lúc chỉ **một** khung vẽ hình (`RichVideoSurface`): `AVPlayer` gắn nhiều `AVPlayerLayer` thì chỉ layer tạo sau cùng
/// có hình ⇒ khi `isFullscreen` khung tại chỗ gỡ layer của nó, thu về mới gắn lại.
@MainActor
@Observable
final class RichVideoPlayback {
    let src: String
    let player: AVPlayer
    private(set) var isPlaying = false
    private(set) var isBuffering = false
    private(set) var currentSeconds: Double = 0
    private(set) var durationSeconds: Double = 0
    private(set) var bufferedSeconds: Double = 0
    private(set) var isMuted = false
    /// Khung hình của video (`presentationSize`); `.zero` khi chưa biết.
    private(set) var videoSize: CGSize = .zero
    private(set) var isStopped = false
    /// Đang ở màn toàn màn — khung tại chỗ chỉ hiện chỗ giữ, không vẽ hình, không tự dừng khi cuộn khuất.
    var isFullscreen = false

    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var statusObservation: NSKeyValueObservation?
    @ObservationIgnored private var endObserver: NSObjectProtocol?
    @ObservationIgnored private var reachedEnd = false
    @ObservationIgnored private var isBoosted = false

    init?(src: String, headers: [String: String]) {
        guard let player = RichMediaPlayerView.makePlayer(url: src, headers: headers) else { return nil }
        self.src = src
        self.player = player
        installObservers()
    }

    var hasDuration: Bool { durationSeconds > 0 }

    // MARK: - Điều khiển

    func play() {
        guard !isStopped else { return }
        if reachedEnd {
            reachedEnd = false
            seek(to: 0)
        }
        player.play()
    }

    func pause() {
        player.pause()
    }

    func togglePlayPause() {
        if isPlaying { pause() } else { play() }
    }

    func seek(by delta: Double) {
        seek(to: currentSeconds + delta)
    }

    func seek(to seconds: Double) {
        let upper = hasDuration ? durationSeconds : max(seconds, 0)
        let target = min(max(0, seconds), upper)
        if target < upper { reachedEnd = false }
        currentSeconds = target
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func setMuted(_ muted: Bool) {
        isMuted = muted
        player.isMuted = muted
    }

    /// Nhấn giữ khung toàn màn: tạm phát 2× (như trình phát phim).
    func setTemporaryBoost(_ active: Bool) {
        guard active != isBoosted else { return }
        isBoosted = active
        if active {
            guard isPlaying else { isBoosted = false; return }
            player.rate = 2
        } else if isPlaying {
            player.rate = 1
        }
    }

    /// Dừng hẳn và nhả item (rời bài, video khác bắt đầu). Không phát lại được — muốn xem lại thì tạo bản mới.
    func stop() {
        guard !isStopped else { return }
        isStopped = true
        player.pause()
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        timeObserver = nil
        statusObservation?.invalidate()
        statusObservation = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        player.replaceCurrentItem(with: nil)
        isPlaying = false
        isBuffering = false
    }

    // MARK: - Quan sát

    private func installObservers() {
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            let seconds = time.seconds
            MainActor.assumeIsolated {
                self?.handleTick(seconds: seconds)
            }
        }
        // KVO không chắc giao trên main ⇒ hop qua Task (khuôn `VideoPlaybackSession.installPlayerObservers`).
        statusObservation = player.observe(\.timeControlStatus, options: [.initial, .new]) { [weak self] _, _ in
            let owner = self
            Task { @MainActor in
                owner?.handleStatusChange()
            }
        }
        if let item = player.currentItem {
            endObserver = NotificationCenter.default.addObserver(
                forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.reachedEnd = true
                    self?.isBoosted = false
                }
            }
        }
    }

    private func handleTick(seconds: Double) {
        guard !isStopped else { return }
        if seconds.isFinite { currentSeconds = max(0, seconds) }
        guard let item = player.currentItem else { return }
        let duration = item.duration.seconds
        if duration.isFinite, duration > 0, duration != durationSeconds { durationSeconds = duration }
        if let range = item.loadedTimeRanges.last?.timeRangeValue {
            let end = range.end.seconds
            if end.isFinite { bufferedSeconds = end }
        }
        let size = item.presentationSize
        if size != videoSize, size.width > 0, size.height > 0 { videoSize = size }
    }

    private func handleStatusChange() {
        guard !isStopped else { return }
        let status = player.timeControlStatus
        isPlaying = status != .paused
        isBuffering = status == .waitingToPlayAtSpecifiedRate
    }
}
