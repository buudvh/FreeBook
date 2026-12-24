import Foundation
import AVFoundation

/// Điều khiển phát (phát/dừng, tua, tốc độ, nhấn giữ 2×), Now Playing và nối với màn khoá.
extension VideoPlaybackSession {
    // MARK: - Phát / dừng

    func play() {
        guard launch != nil else { return }
        autoplayBlockedByTTS = false
        if embedContent != nil {
            if canControlEmbed { playEmbed() } else { requestScreen() }
            return
        }
        guard player.currentItem != nil else {
            if case .failed = phase { retry() }
            return
        }
        if reachedEndOfItem || isAtEndOfCurrentItem() {
            seek(to: 0)
        }
        prepareAudioForPlayback()
        player.play()
    }

    /// Dừng do người dùng (nút, hub, màn khoá) ⇒ thôi giữ phát sau thu nhỏ.
    func pause() {
        keepPlayingDeadline = 0
        if canControlEmbed { embedControl.send(VideoEmbedControlScript.pauseCall) }
        player.pause()
    }

    /// Nút phát/dừng của màn hình, hub và màn khoá. Trang nhúng chưa / không điều khiển được (`+Embed`) ⇒ mở lại màn.
    func togglePlayPause() {
        if embedContent != nil {
            if canControlEmbed, isPlaying { pause() } else { play() }
            return
        }
        if player.timeControlStatus == .paused {
            play()
        } else {
            pause()
        }
    }

    /// TTS bắt đầu/tiếp tục đọc (`VideoNowPlayingCoordinator.yieldToTTS`) — kể cả khi video chưa giữ phiên (đang nạp
    /// item, đang nhúng trang). Cờ đặt TRƯỚC mọi guard: item nạp xong (`readyToPlay`) không được tự phát dập TTS.
    /// Video đang tắt tiếng không giành âm thanh ⇒ phát tiếp cùng TTS, không bật cờ (việc trả điều khiển màn
    /// khoá cho TTS vẫn do `yieldToTTS` làm).
    func pauseForTTS() {
        guard launch != nil else { return }
        guard !isMuted else {
            AppLogger.shared.log("🔇 [VideoPlayer] TTS bắt đầu phát, video đang tắt tiếng ⇒ không tạm dừng video")
            return
        }
        autoplayBlockedByTTS = true
        if embedContent != nil {
            // Trang có thể có media ngoài phim (hoặc phim chưa điều khiển được) ⇒ nhờ WKWebView đang hiện dừng hết.
            // Màn đã thu nhỏ thì WKWebView đã bị huỷ cùng màn, không còn gì phát.
            AppLogger.shared.log("⏸️ [VideoPlayer] TTS bắt đầu phát ⇒ tạm dừng media trang nhúng")
            embedPauseRequest += 1
            return
        }
        guard player.timeControlStatus != .paused else { return }
        AppLogger.shared.log("⏸️ [VideoPlayer] TTS bắt đầu phát ⇒ tạm dừng video")
        player.pause()
    }

    /// Người dùng chủ động chọn phát (mở phim mới, chọn tập, chọn server, thử lại): bỏ cờ nhường TTS và tạm dừng TTS
    /// ngay để item mới tự phát khi sẵn sàng. Tự sang tập kế lúc hết tập **không** đi qua đây — vẫn tôn trọng cờ.
    /// Video đang tắt tiếng ⇒ để TTS đọc tiếp.
    func beginUserRequestedPlayback() {
        autoplayBlockedByTTS = false
        if !isMuted {
            // Video có tiếng ⇒ trình nghe âm thanh nhường ngay (tạm dừng, bài đang nạp không tự phát), không chờ item sẵn sàng.
            AudioNowPlayingCoordinator.shared.yieldToOtherMedia()
        }
        let tts = TTSManager.shared
        guard tts.isPlaying else { return }
        guard !isMuted else {
            AppLogger.shared.log("🔇 [VideoPlayer] Người dùng chọn phát video đang tắt tiếng ⇒ để TTS đọc tiếp")
            return
        }
        AppLogger.shared.log("⏸️ [VideoPlayer] Người dùng chọn phát video ⇒ tạm dừng TTS")
        tts.pause()
    }

    // MARK: - Tắt tiếng

    /// Video tắt tiếng không giành âm thanh của TTS (`prepareAudioForPlayback`, `pauseForTTS`, `readyToPlay`). Trang nhúng
    /// đọc `isMuted` qua `VideoEmbedWebView`.
    ///
    /// Gán `player.isMuted` (gắn với player ⇒ đổi tập vẫn giữ). Bật tiếng lại khi video đang phát (kể cả đang chờ đệm)
    /// ⇒ lấy lại âm thanh như lúc bắt đầu phát (`prepareAudioForPlayback`: dừng TTS nếu đang đọc, cấu hình
    /// `AVAudioSession`, giữ màn khoá); item đang đệm sắp tự phát mà TTS đang đọc ⇒ dừng TTS để `readyToPlay` tự phát
    /// có tiếng. Tắt tiếng **không** tự cho TTS đọc tiếp.
    func setMuted(_ muted: Bool) {
        if player.isMuted != muted { player.isMuted = muted }
        guard isMuted != muted else { return }
        isMuted = muted
        AppLogger.shared.log(muted ? "🔇 [VideoPlayer] Tắt tiếng video" : "🔊 [VideoPlayer] Bật tiếng video")
        guard !muted, launch != nil else { return }
        if embedContent != nil {
            prepareAudioForPlayback(claimRemoteControls: false)
            return
        }
        let tts = TTSManager.shared
        if player.timeControlStatus != .paused {
            if tts.isPlaying {
                AppLogger.shared.log("🔊 [VideoPlayer] Bật tiếng khi video đang phát, TTS đang đọc ⇒ video lấy lại âm thanh")
            }
            prepareAudioForPlayback()
        } else if phase == .buffering, !autoplayBlockedByTTS, tts.isPlaying {
            AppLogger.shared.log("⏸️ [VideoPlayer] Bật tiếng khi item đang đệm, TTS đang đọc ⇒ tạm dừng TTS để video tự phát có tiếng")
            tts.pause()
        }
    }

    /// Nút âm lượng cứng lúc màn trình phát đang hiện (`VideoVolumeObserver`): phim đang tắt tiếng mà TTS **không**
    /// đọc ⇒ bật tiếng (bấm nút âm lượng = muốn nghe). TTS đang đọc ⇒ giữ tắt tiếng, màn chỉ hiện thanh (anh Bửu chốt):
    /// bật tiếng lúc đó là dừng TTS.
    func handleHardwareVolumeChange() {
        guard isMuted, launch != nil, isScreenAttached else { return }
        guard !TTSManager.shared.isPlaying else {
            AppLogger.shared.log("🔇 [VideoPlayer] Nút âm lượng cứng: TTS đang đọc ⇒ giữ tắt tiếng phim, chỉ hiện thanh")
            return
        }
        // Như TTS: đang nghe nhạc thì bấm âm lượng là chỉnh tiếng nhạc, không giành âm thanh cho phim.
        guard !AudioPlaybackFlag.isPlaying else {
            AppLogger.shared.log("🔇 [VideoPlayer] Nút âm lượng cứng: trình nghe âm thanh đang phát ⇒ giữ tắt tiếng phim, chỉ hiện thanh")
            return
        }
        AppLogger.shared.log("🔊 [VideoPlayer] Nút âm lượng cứng ⇒ bỏ tắt tiếng phim")
        setMuted(false)
    }

    // MARK: - Tua

    func seek(by delta: Double) {
        seek(to: currentPlaybackTime + delta)
    }

    /// Kẹp trong `[0, độ dài − 0,5]`. Cập nhật `currentSeconds` ngay để thanh tua không giật lùi chờ tick.
    func seek(to seconds: Double) {
        guard embedContent == nil else {
            seekEmbed(to: seconds)
            return
        }
        guard launch != nil, let item = player.currentItem else { return }
        var target = max(0, seconds.isFinite ? seconds : 0)
        let duration = item.duration.seconds
        if duration.isFinite, duration > 0 {
            target = min(target, max(0, duration - 0.5))
        }
        currentSeconds = target
        reachedEndOfItem = false
        if skipTargetSeconds != nil { skipTargetSeconds = nil }
        let tolerance = CMTime(seconds: 0.3, preferredTimescale: 600)
        player.seek(
            to: CMTime(seconds: target, preferredTimescale: 600),
            toleranceBefore: tolerance,
            toleranceAfter: tolerance
        ) { [weak self] _ in
            let owner = self
            Task { @MainActor in
                owner?.publishNowPlaying()
            }
        }
    }

    // MARK: - Tốc độ

    static let playbackRates: [Float] = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2]

    /// `defaultRate` để `play()` (sau tạm dừng, sau `readyToPlay` của tập kế) giữ tốc độ đã chọn.
    func setPlaybackRate(_ rate: Float) {
        playbackRate = rate
        player.defaultRate = rate
        if canControlEmbed, !isBoosting { embedControl.send(VideoEmbedControlScript.rateCall(rate)) }
        if player.timeControlStatus != .paused, !isBoosting {
            player.rate = rate
        }
        AppLogger.shared.log("⏩ [VideoPlayer] Tốc độ phát: \(rate)×")
        publishNowPlaying()
    }

    /// Nhấn giữ: tạm phát 2×, thả ra thì về tốc độ đã chọn. Không đổi `defaultRate`.
    func setTemporaryBoost(_ active: Bool) {
        guard active != isBoosting else { return }
        // Thả tay luôn được xử lý (kể cả khi item vừa đổi) để không kẹt cờ 2×.
        if active, !hasPlayableItem { return }
        isBoosting = active
        if canControlEmbed { embedControl.send(VideoEmbedControlScript.rateCall(active ? 2 : playbackRate)) }
        guard player.timeControlStatus != .paused else { return }
        player.rate = active ? 2 : playbackRate
    }

    // MARK: - Now Playing / màn khoá

    func installRemoteActions() {
        VideoNowPlayingCoordinator.shared.actions = VideoNowPlayingCoordinator.Actions(
            play: { [weak self] in self?.play() },
            pause: { [weak self] in self?.pause() },
            togglePlayPause: { [weak self] in self?.togglePlayPause() },
            skip: { [weak self] delta in self?.seek(by: delta) },
            nextEpisode: { [weak self] in self?.playNextEpisode() },
            seek: { [weak self] seconds in self?.seek(to: seconds) },
            pauseForTTS: { [weak self] in self?.pauseForTTS() }
        )
    }
}
