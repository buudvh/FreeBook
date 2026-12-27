import AVFoundation
import Combine
import Foundation

/// Phát nhạc nền dưới giọng TTS. Chỉ sống theo phiên TTS: có phiên và đang đọc ⇒ phát lặp; dừng hẳn ⇒ tắt ngay.
///
/// Dùng chung phiên âm thanh của TTS, không tự bật / tắt phiên. Nghe `TTSManager` qua `$isPlaying` / `$playingBookId`,
/// không chen vào đường phát của nó; chỗ duy nhất TTS gọi sang là `stopForSleepTimer`.
@MainActor
final class TTSMusicPlayer {
    static let shared = TTSMusicPlayer()

    /// TTS tắt rồi bật `isPlaying` lúc sang chương / tua: chờ chừng này rồi mới coi là tạm dừng thật.
    private static let pauseGrace: TimeInterval = 1.2
    private static let fadeOut: TimeInterval = 0.6
    private static let sleepFadeSeconds = 60

    private var player: AVAudioPlayer?
    private var soundId = ""
    private var subscriptions = Set<AnyCancellable>()
    private var pauseTask: Task<Void, Never>?
    private var monitor: Timer?
    /// Hẹn giờ vừa hết / rút tai nghe: im tới khi TTS đọc lại, kể cả khi tắt "Dừng nhạc khi tạm dừng đọc".
    private var waitsForReading = false

    private init() {}

    func start() {
        guard subscriptions.isEmpty else { return }
        let tts = TTSManager.shared
        tts.$isPlaying.removeDuplicates()
            .sink { _ in Task { @MainActor in TTSMusicPlayer.shared.refresh() } }
            .store(in: &subscriptions)
        tts.$playingBookId.removeDuplicates()
            .sink { bookId in
                // Dừng hẳn: phải im trước khi TTS trả phiên âm thanh, còn tiếng thì iOS không cho trả.
                if bookId.isEmpty { MainActor.assumeIsolated { TTSMusicPlayer.shared.stop() } }
                Task { @MainActor in TTSMusicPlayer.shared.refresh() }
            }
            .store(in: &subscriptions)
        NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { note in
                let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
                guard raw == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
                MainActor.assumeIsolated { TTSMusicPlayer.shared.silenceUntilReading() }
            }
            .store(in: &subscriptions)
    }

    /// Hẹn giờ của TTS vừa dừng đọc.
    func stopForSleepTimer() {
        silenceUntilReading()
    }

    /// Đưa nhạc về đúng trạng thái theo TTS và cài đặt. Gọi lúc nào cũng được.
    func refresh() {
        let tts = TTSManager.shared
        guard !tts.playingBookId.isEmpty else { return stop() }
        let config = TTSMusicStore.shared.config(bookId: tts.playingBookId)
        guard config.isEnabled else { return fadeOutAndPause() }
        guard let url = TTSMusicLibrary.url(soundId: config.soundId) else {
            fadeOutAndPause()
            if tts.isPlaying { TTSMusicDownloader.shared.downloadForPlayback(id: config.soundId) }
            return
        }

        if tts.isPlaying {
            waitsForReading = false
            cancelPause()
            play(url: url, config: config)
        } else if player?.isPlaying == true {
            if keepsPlayingWhilePaused(config) {
                cancelPause()
                play(url: url, config: config)
            } else {
                schedulePause()
            }
        }
    }

    // MARK: - Phát

    private func keepsPlayingWhilePaused(_ config: TTSMusicConfig) -> Bool {
        !config.pausesWithReading && !waitsForReading
            && !AudioPlaybackFlag.isPlaying && !VideoNativePlaybackFlag.isPlaying && !ShortFeedPlaybackFlag.isPlaying
    }

    private func play(url: URL, config: TTSMusicConfig) {
        if player == nil || soundId != config.soundId {
            player?.stop()
            player = nil
            do {
                let next = try AVAudioPlayer(contentsOf: url)
                next.numberOfLoops = -1
                next.volume = 0
                player = next
                soundId = config.soundId
            } catch {
                AppLogger.shared.log("❌ [TTSMusic] Không mở được tiếng nền \(config.soundId): \(error.localizedDescription)")
                return
            }
        }
        guard let player else { return }
        if !player.isPlaying {
            player.volume = 0
            guard player.play() else {
                AppLogger.shared.log("❌ [TTSMusic] Không phát được tiếng nền \(config.soundId)")
                return
            }
            AppLogger.shared.log("🎶 [TTSMusic] Phát \(config.soundId), âm lượng \(Int(config.volume * 100))%")
        }
        player.setVolume(Float(config.volume * sleepFactor(config)), fadeDuration: 0.9)
        startMonitor()
    }

    /// Phút cuối của hẹn giờ theo phút: nhỏ dần đều về 0. Hẹn theo chương không biết trước còn bao lâu nên không nhỏ dần.
    private func sleepFactor(_ config: TTSMusicConfig) -> Double {
        let tts = TTSManager.shared
        guard config.fadesBeforeSleepTimer, case .minutes = tts.timerMode, tts.sleepTimerRemainingSeconds > 0 else { return 1 }
        return min(1, Double(tts.sleepTimerRemainingSeconds) / Double(Self.sleepFadeSeconds))
    }

    // MARK: - Dừng

    private func silenceUntilReading() {
        waitsForReading = true
        fadeOutAndPause()
    }

    private func schedulePause() {
        guard pauseTask == nil else { return }
        pauseTask = Task {
            try? await Task.sleep(for: .seconds(Self.pauseGrace))
            guard !Task.isCancelled else { return }
            fadeOutAndPause()
        }
    }

    private func fadeOutAndPause() {
        cancelPause()
        stopMonitor()
        guard let player, player.isPlaying else { return }
        player.setVolume(0, fadeDuration: Self.fadeOut)
        pauseTask = Task {
            try? await Task.sleep(for: .seconds(Self.fadeOut))
            guard !Task.isCancelled else { return }
            player.pause()
            pauseTask = nil
        }
    }

    private func stop() {
        cancelPause()
        stopMonitor()
        player?.stop()
        player = nil
        soundId = ""
        waitsForReading = false
    }

    private func cancelPause() {
        pauseTask?.cancel()
        pauseTask = nil
    }

    // MARK: - Nhịp 1 giây lúc đang phát

    /// Theo số giây còn lại của hẹn giờ, và tắt nhạc khi phim / trình nghe âm thanh bắt đầu phát lúc TTS đang tạm dừng.
    private func startMonitor() {
        guard monitor == nil else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated { TTSMusicPlayer.shared.refresh() }
        }
        RunLoop.main.add(timer, forMode: .common)
        monitor = timer
    }

    private func stopMonitor() {
        monitor?.invalidate()
        monitor = nil
    }
}
