import AVFoundation
import Foundation

/// Phát từng câu thuyết minh bằng `AVAudioPlayer` riêng và hạ tiếng phim trong lúc đọc. Không qua `TTSManager`:
/// `TTSManager` phát là phim bị tạm dừng.
@MainActor
final class VideoDubbingSpeaker {
    private let filmPlayer: AVPlayer
    private var audio: AVAudioPlayer?
    private var isPaused = false
    private var rampTask: Task<Void, Never>?
    private var filmTarget: Float = 1

    init(filmPlayer: AVPlayer) {
        self.filmPlayer = filmPlayer
    }

    /// Đang giữ một câu chưa đọc hết (kể cả đang tạm dừng theo phim).
    var isBusy: Bool {
        guard let audio else { return false }
        return isPaused || audio.isPlaying
    }

    func play(_ clip: VideoDubbingClip, rate: Double, volume: Double) -> Bool {
        audio?.stop()
        isPaused = false
        guard let player = try? AVAudioPlayer(data: clip.data) else {
            audio = nil
            return false
        }
        player.enableRate = true
        player.rate = Float(rate)
        player.volume = Float(volume)
        audio = player
        return player.play()
    }

    func setVolume(_ volume: Double) {
        audio?.volume = Float(volume)
    }

    func pause() {
        guard let audio, audio.isPlaying else { return }
        audio.pause()
        isPaused = true
    }

    func resume() {
        guard isPaused, let audio else { return }
        isPaused = false
        audio.play()
    }

    func stop() {
        audio?.stop()
        audio = nil
        isPaused = false
    }

    /// Đổi tiếng phim trong khoảng 0,2 giây cho khỏi giật.
    func setFilmVolume(_ target: Double) {
        let target = Float(target)
        guard target != filmTarget else { return }
        filmTarget = target
        rampTask?.cancel()
        let start = filmPlayer.volume
        rampTask = Task { [filmPlayer] in
            for step in 1...5 {
                try? await Task.sleep(nanoseconds: 40_000_000)
                guard !Task.isCancelled else { return }
                filmPlayer.volume = start + (target - start) * Float(step) / 5
            }
        }
    }

    func restoreFilmVolume() {
        rampTask?.cancel()
        rampTask = nil
        filmTarget = 1
        filmPlayer.volume = 1
    }
}
