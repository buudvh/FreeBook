import Foundation

/// Nút của app cho phim nhúng trang (`VideoEmbedControlScript`): trang vẫn phát phim ở dưới, app nhận trạng thái và gửi
/// lệnh phát / dừng, tua, tốc độ.
///
/// - Trang giữ nút và nhận chạm cho tới khi phim chạy thật (đang nạp, quảng cáo, cần bấm mới phát); lúc đó mới đổi sang nút
///   của app (`usesAppControlsOnEmbed`). Không tìm được phim điều khiển được, hoặc YouTube ⇒ như cũ.
/// - Giây đã lưu áp ở lần phát đầu của trang. Trang có thể tự mở ở giữa phim (tập là mốc trong một video dài) ⇒ chip "Xem
///   từ đầu" tua về chỗ trang mở, không phải giây 0.
/// - WebView chết cùng màn ⇒ thu nhỏ vẫn dừng phim như cũ; mở lại thì xem tiếp từ giây đang xem.
/// - Hết phim nhúng không tự sang tập kế: nhiều trang nối tập bằng một video dài hoặc tự sang tập.
extension VideoPlaybackSession {
    /// App đang điều khiển phim nhúng, kể cả lúc người dùng chọn hiện nút của trang.
    var canControlEmbed: Bool { embedContent != nil && embedControl.isAvailable }

    /// Nút + cử chỉ của app đang phủ trên phim nhúng, giao diện trang bị ẩn.
    var usesAppControlsOnEmbed: Bool { canControlEmbed && !embedControl.usesPageControls }

    /// Các nút chỉ có nghĩa khi app điều khiển được phim (tốc độ, hẹn giờ tắt…).
    var hasAppControls: Bool { embedContent == nil || usesAppControlsOnEmbed }

    func setUsesPageControls(_ value: Bool) {
        guard embedControl.usesPageControls != value else { return }
        AppLogger.shared.log("🌐 [VideoPlayer] Phim nhúng: \(value ? "dùng nút của trang" : "dùng nút của app")")
        if value { setTemporaryBoost(false) }
        embedControl.usesPageControls = value
    }

    // MARK: - Trạng thái từ trang

    func handleEmbedState(_ state: VideoEmbedMediaState) {
        guard launch != nil, embedContent != nil else { return }
        guard state.isAvailable else {
            guard embedControl.isAvailable else { return }
            AppLogger.shared.log("🌐 [VideoPlayer] Trang nhúng không còn phim để điều khiển (quảng cáo / đổi nguồn) ⇒ trả nút cho trang")
            setTemporaryBoost(false)
            applyEmbedPlaying(false, isWaiting: false)
            embedControl.isAvailable = false
            return
        }
        embedControl.videoSize = state.videoSize
        if durationSeconds != state.duration { durationSeconds = state.duration }
        if !embedControl.isAvailable {
            embedControl.isAvailable = true
            AppLogger.shared.log("🌐 [VideoPlayer] Điều khiển được phim nhúng (\(Int(state.seconds))/\(Int(state.duration))s, \(Int(state.videoSize.width))x\(Int(state.videoSize.height)))")
            if playbackRate != 1 { embedControl.send(VideoEmbedControlScript.rateCall(playbackRate)) }
        }
        if !embedControl.hasPlayed {
            embedControl.hasPlayed = true
            showPendingStartNotice()
            if resumeEmbedIfNeeded(startSeconds: state.seconds) { return }
        }
        applyEmbedTime(state)
        applyEmbedPlaying(state.isPlaying, isWaiting: state.isWaiting)
        if state.hasEnded, !reachedEndOfItem {
            reachedEndOfItem = true
            AppLogger.shared.log("🏁 [VideoPlayer] Hết phim nhúng")
            _ = stopAtEndOfEpisodeForSleepTimer()
        } else if !state.hasEnded, reachedEndOfItem {
            reachedEndOfItem = false
        }
    }

    /// `true` ⇒ đã gửi lệnh tua, giây của lượt báo này đã cũ.
    private func resumeEmbedIfNeeded(startSeconds: Double) -> Bool {
        guard let resume = pendingResumeSeconds else { return false }
        pendingResumeSeconds = nil
        guard abs(Double(resume) - startSeconds) > 5 else { return false }
        AppLogger.shared.log("⏩ [VideoPlayer] Phim nhúng: tua tới giây đã lưu \(resume) (trang mở ở \(Int(startSeconds)))")
        seek(to: Double(resume))
        seekChip.resumeDidApply(seconds: resume, loadGeneration: loadGeneration, startSeconds: startSeconds)
        return true
    }

    private func applyEmbedTime(_ state: VideoEmbedMediaState) {
        if abs(currentSeconds - state.seconds) >= 0.2 { currentSeconds = state.seconds }
        if abs(bufferedSeconds - state.buffered) >= 0.5 { bufferedSeconds = state.buffered }
        updateCue(at: state.seconds)
        if state.isPlaying, ProcessInfo.processInfo.systemUptime - lastProgressSaveUptime >= 10 {
            saveProgress(reason: "định kỳ, nhúng")
        }
    }

    private func applyEmbedPlaying(_ playing: Bool, isWaiting: Bool) {
        if isBuffering != isWaiting { isBuffering = isWaiting }
        guard isPlaying != playing else { return }
        isPlaying = playing
        if playing { autoplayBlockedByTTS = false }
        refreshIdleTimer()
        if !playing { saveProgress(reason: "tạm dừng, nhúng") }
    }

    /// Giây để lưu tiến độ của phim nhúng; `nil` = đang ở cuối phim, giữ giây đã lưu.
    func embedSecondsToSave() -> Int? {
        guard embedControl.hasPlayed else { return pendingResumeSeconds ?? embedProgressSeconds }
        if reachedEndOfItem || (durationSeconds > 0 && currentSeconds >= durationSeconds - 1) { return nil }
        return Int(currentSeconds)
    }

    // MARK: - Lệnh xuống trang

    func playEmbed() {
        if durationSeconds > 0, currentSeconds >= durationSeconds - 1 { seek(to: 0) }
        prepareAudioForPlayback(claimRemoteControls: false)
        embedControl.send(VideoEmbedControlScript.playCall)
    }

    func seekEmbed(to seconds: Double) {
        guard canControlEmbed else { return }
        var target = max(0, seconds.isFinite ? seconds : 0)
        if durationSeconds > 0 { target = min(target, max(0, durationSeconds - 0.5)) }
        currentSeconds = target
        reachedEndOfItem = false
        updateCue(at: target)
        embedControl.send(VideoEmbedControlScript.seekCall(target))
    }

    // MARK: - Vòng đời WebView

    /// WebView đã gỡ cùng màn (thu nhỏ) mà phiên còn giữ trang này ⇒ nhớ giây để lần mở lại xem tiếp.
    func embedPageDidClose(_ owner: ObjectIdentifier) {
        guard embedControl.disconnect(owner), launch != nil, embedContent != nil else { return }
        if embedControl.hasPlayed, let seconds = embedSecondsToSave(), seconds > 5 { pendingResumeSeconds = seconds }
        setTemporaryBoost(false)
        applyEmbedPlaying(false, isWaiting: false)
        embedControl.resetPage()
    }
}
