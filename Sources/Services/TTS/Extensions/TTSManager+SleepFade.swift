import AVFoundation
import Combine
import Foundation

/// **Nhỏ dần trước khi hẹn giờ tắt TTS dừng** (2026-12-15, plan mục 3 — trước đó hết giờ là tắt phụt).
///
/// - Hẹn theo phút: 20 giây cuối (`sleepFadeWindowSeconds`).
/// - Hẹn theo chương ("Hết chương", hoặc chương cuối của "Hết N chương"): khi **đoạn cuối** (dòng cha cuối) của chương
///   đang phát. Vùng nhỏ dần = `min(20 s, thời lượng còn lại)` chốt lúc bắt đầu; thời lượng còn lại = phần chưa phát của
///   chunk đang phát (đọc từ trình phát) + tiếng đã tổng hợp của các chunk sau (`preloadedDurations`, đoạn kế đã nạp của
///   hàng đợi offline) + ước theo số chữ cho chunk chưa tổng hợp (`estimatedCharactersPerSecond`), chia tốc độ phát. Ước
///   sai thì hoặc còn chút tiếng lúc dừng, hoặc im vài giây trước khi dừng.
/// - Hệ số = (giây còn lại / vùng)² — tai nghe nhỏ đều hơn hạ tuyến tính; trong một lượt chỉ giảm (ước lại không làm to
///   lên). Sang lượt khác ⇒ tính lại từ 1; hẹn theo chương còn tính lại khi lùi về chunk trước (tua lùi). Hẹn theo phút
///   chỉ theo thời gian: sang chương (chỉ số chunk về 0) giữa 20 giây cuối không làm to lại.
/// - Áp bằng `AVAudioPlayer.volume` (≤ 1) cho trình phát offline (`NghiAudioPlayerQueue`, cả player đang phát lẫn player kế)
///   và online (`audioPlayer`): đây là **giảm thêm** trên tiếng đã qua `TTSPlaybackVolumeStage` (bước đó nhân mẫu để to quá
///   100 % — `volume` của iOS không làm được), không thay nó. Trình phát tạo mới giữa lúc nhỏ dần nhận hệ số hiện tại
///   (`NghiAudioPlayerQueue.fadeVolume`, `sleepFadeGain` ở `playAudioData`).
/// - Siri: `AVSpeechUtterance.volume` không đổi được giữa câu ⇒ chỉ hạ theo từng chunk (câu kế nhận mức ước cho lúc nó
///   bắt đầu).
/// - Dừng xong (hết giờ, hết chương), đổi / huỷ hẹn giờ, dừng hẳn ⇒ `resetSleepFade` trả 1 — `pause()` giữ trình phát để
///   phát tiếp, không trả thì lần phát sau im.
///
/// Nhịp tính: nhịp 0,25 s (`fadeTicker`) chỉ chạy trong vùng nhỏ dần; thêm mỗi nhịp đếm phút, mỗi chunk thành tiếng
/// (`commitAudibleParagraphState`), mỗi lần phát ⇄ tạm dừng (`$isPlaying`). Tạm dừng giữa lúc nhỏ dần ⇒ giữ mức (trình phát
/// đứng yên), phát tiếp thì hạ tiếp từ đó.
extension TTSManager {
    static let sleepFadeWindowSeconds: Double = 20
    /// Khoá lượt nhỏ dần của hẹn theo phút.
    private static let minuteFadeEpisode = "phút"
    /// Ước thời lượng chunk chưa tổng hợp: ~16 ký tự / giây ở tốc độ 1× (≈ 4–5 âm tiết tiếng Việt).
    static let estimatedCharactersPerSecond: Double = 16
    private static let sleepFadeTickInterval: TimeInterval = 0.25

    private enum SleepFadeTarget {
        /// Ngoài vùng nhỏ dần ⇒ âm lượng 1.
        case inactive
        /// Trong vùng nhưng không tiến (tạm dừng, đang chờ tổng hợp) ⇒ giữ mức.
        case frozen
        /// `laterSeconds` = phần sau chunk đang phát — mức của câu Siri kế.
        case active(episode: String, secondsLeft: Double, laterSeconds: Double)
    }

    /// Hệ số cho trình phát online tạo mới (`playAudioData`).
    var sleepFadeGain: Float { sleepTimerState.fadeGain }

    /// Mỗi nhịp 1 s của mốc phút (`scheduleSleepTimerTick`).
    func noteSleepTimerTick() {
        sleepTimerState.lastMinuteTickUptime = ProcessInfo.processInfo.systemUptime
        refreshSleepFade()
    }

    /// Một chunk vừa thành tiếng (`commitAudibleParagraphState`, mọi trình đọc).
    func noteSleepFadeChunkAudible() {
        guard timerMode != .off || sleepTimerState.fadeGain < 1 else { return }
        refreshSleepFade()
    }

    func refreshSleepFade() {
        if timerMode != .off { installSleepFadePlayStateObserverIfNeeded() }
        switch sleepFadeTarget() {
        case .inactive:
            if sleepTimerState.fadeGain < 1 || sleepTimerState.fadeEpisodeKey != nil {
                resetSleepFade(reason: "ra khỏi vùng nhỏ dần")
            } else {
                stopSleepFadeTicker()
            }
        case .frozen:
            stopSleepFadeTicker()
        case .active(let episode, let secondsLeft, let laterSeconds):
            let state = sleepTimerState
            let isMinuteFade = episode == Self.minuteFadeEpisode
            let rewound = !isMinuteFade && currentParagraphIndex < state.fadeLastChunkIndex
            if state.fadeEpisodeKey != episode || rewound {
                state.fadeEpisodeKey = episode
                // Phút: vùng luôn 20 s (mức = thời gian còn lại); chương: chốt theo thời lượng ước còn lại.
                state.fadeWindowSeconds = isMinuteFade
                    ? Self.sleepFadeWindowSeconds
                    : max(0.5, min(Self.sleepFadeWindowSeconds, secondsLeft))
                state.fadeGain = 1
                AppLogger.shared.log(
                    "⏱️ [TTSSleepFade] Bắt đầu nhỏ dần: còn \(String(format: "%.1f", secondsLeft)) s, vùng "
                        + "\(String(format: "%.1f", state.fadeWindowSeconds ?? 0)) s (chunk \(currentParagraphIndex), \(tool))"
                )
            }
            state.fadeLastChunkIndex = currentParagraphIndex
            let window = state.fadeWindowSeconds ?? Self.sleepFadeWindowSeconds
            let gain = min(state.fadeGain, Self.sleepFadeCurve(secondsLeft / window))
            let siriGain = min(gain, Self.sleepFadeCurve(laterSeconds / window))
            applySleepFadeGain(gain, siriGain: siriGain, ramp: Self.sleepFadeTickInterval)
            startSleepFadeTickerIfNeeded()
        }
    }

    /// Trả âm lượng 1 ngay + quên lượt nhỏ dần. Gọi sau khi dừng vì hẹn giờ, khi đổi / huỷ hẹn giờ và khi dừng hẳn.
    func resetSleepFade(reason: String) {
        stopSleepFadeTicker()
        let state = sleepTimerState
        let wasFading = state.fadeGain < 1 || state.fadeEpisodeKey != nil
        state.fadeEpisodeKey = nil
        state.fadeWindowSeconds = nil
        state.fadeLastChunkIndex = -1
        guard wasFading else { return }
        applySleepFadeGain(1, siriGain: 1, ramp: 0.3)
        AppLogger.shared.log("⏱️ [TTSSleepFade] Trả âm lượng 1 (\(reason))")
    }

    // MARK: - Tính

    private static func sleepFadeCurve(_ progress: Double) -> Float {
        let clamped = max(0, min(1, progress))
        return Float(clamped * clamped)
    }

    private func sleepFadeTarget() -> SleepFadeTarget {
        switch timerMode {
        case .off:
            return .inactive
        case .minutes:
            let remaining = sleepTimerRemainingSeconds
            guard remaining > 0, Double(remaining) <= Self.sleepFadeWindowSeconds else { return .inactive }
            guard isTimerRunning, isPlaying else { return .frozen }
            // Số giây lẻ giữa hai nhịp 1 s ⇒ nhịp 0,25 s hạ mượt thay vì bậc 1 s.
            let sinceTick = ProcessInfo.processInfo.systemUptime - sleepTimerState.lastMinuteTickUptime
            let left = max(0, Double(remaining) - min(1, max(0, sinceTick)))
            return .active(episode: Self.minuteFadeEpisode, secondsLeft: left, laterSeconds: left)
        case .endOfChapter:
            return chapterSleepFadeTarget()
        case .chapters(_, let remaining):
            return remaining <= 1 ? chapterSleepFadeTarget() : .inactive
        }
    }

    /// Chương cuối của hẹn theo chương: chỉ khi chunk đang phát thuộc dòng cha cuối của chương.
    private func chapterSleepFadeTarget() -> SleepFadeTarget {
        guard currentParagraphIndex >= 0, currentParagraphIndex < paragraphs.count,
              let lastParent = paragraphs.last?.paragraphIndex,
              paragraphs[currentParagraphIndex].paragraphIndex == lastParent else { return .inactive }
        let episode = "\(sessionID.uuidString)#\(playingChapterIndex)"
        // Phát tiếp sau khi hẹn giờ vừa dừng ở cuối chương này: TTS đọc lại chunk cuối rồi sang chương kế
        // (`stopsForSleepTimerAtChapterEnd`) ⇒ không nhỏ dần lần nữa.
        guard sleepTimerState.chapterStopMark != episode else { return .inactive }
        guard isPlaying else { return .frozen }
        if tool == "system" {
            let rate = max(0.25, speed)
            let current = estimatedSleepFadeSeconds(chunk: currentParagraphIndex, rate: rate)
            let later = laterChunkSeconds(rate: rate)
            return .active(episode: episode, secondsLeft: current + later, laterSeconds: later)
        }
        guard let current = currentChunkSecondsLeft() else { return .frozen }
        let later = laterChunkSeconds(rate: current.rate)
        return .active(episode: episode, secondsLeft: current.seconds + later, laterSeconds: later)
    }

    /// Phần chưa phát của chunk đang phát (giây thật) + tốc độ phát của trình phát đó. `nil` ⇒ chưa có tiếng (đang tổng hợp).
    private func currentChunkSecondsLeft() -> (seconds: Double, rate: Double)? {
        let player: AVAudioPlayer?
        if TTSManager.isLocalEngine(tool) {
            guard nghiAudioPlayerQueue.currentItem?.paragraphIndex == currentParagraphIndex else { return nil }
            player = nghiAudioPlayerQueue.currentPlayer
        } else {
            player = audioPlayer
        }
        guard let player, player.duration > 0 else { return nil }
        let rate = Double(max(player.rate, 0.25))
        return (max(0, player.duration - player.currentTime) / rate, rate)
    }

    private func laterChunkSeconds(rate: Double) -> Double {
        var total = 0.0
        var index = currentParagraphIndex + 1
        while index < paragraphs.count {
            if TTSManager.isLocalEngine(tool), nghiAudioPlayerQueue.nextItem?.paragraphIndex == index,
               let prepared = nghiAudioPlayerQueue.preparedNextDuration {
                total += prepared // đã chia tốc độ của player kế
            } else if let synthesized = preloadedDurations[index] {
                total += synthesized / rate
            } else {
                total += estimatedSleepFadeSeconds(chunk: index, rate: rate)
            }
            index += 1
        }
        return total
    }

    private func estimatedSleepFadeSeconds(chunk index: Int, rate: Double) -> Double {
        Double(paragraphs[index].text.count) / (Self.estimatedCharactersPerSecond * max(0.25, rate))
    }

    // MARK: - Áp

    private func applySleepFadeGain(_ gain: Float, siriGain: Float, ramp: TimeInterval) {
        sleepTimerState.fadeGain = gain
        nghiAudioPlayerQueue.setFadeVolume(gain, ramp: ramp)
        if let audioPlayer {
            NghiAudioPlayerQueue.applyFadeVolume(gain, to: audioPlayer, ramp: ramp)
        }
        siriService.utteranceVolume = siriGain
    }

    private func startSleepFadeTickerIfNeeded() {
        guard sleepTimerState.fadeTicker == nil else { return }
        let timer = Timer(timeInterval: Self.sleepFadeTickInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refreshSleepFade()
            }
        }
        timer.tolerance = 0.05
        RunLoop.main.add(timer, forMode: .common)
        sleepTimerState.fadeTicker = timer
    }

    private func stopSleepFadeTicker() {
        sleepTimerState.fadeTicker?.invalidate()
        sleepTimerState.fadeTicker = nil
    }

    /// `$isPlaying` phát **trước** khi giá trị đổi ⇒ nhận ở nhịp main sau rồi mới tính.
    private func installSleepFadePlayStateObserverIfNeeded() {
        guard sleepTimerState.playStateObserver == nil else { return }
        sleepTimerState.playStateObserver = $isPlaying
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self, self.timerMode != .off || self.sleepTimerState.fadeGain < 1 else { return }
                self.refreshSleepFade()
            }
    }
}
