import AVFoundation
import Foundation
import Observation

/// Thuyết minh phim: đọc phụ đề rời của phim đang phát bằng giọng offline, khớp theo đồng hồ của `AVPlayer`.
///
/// - Tổng hợp trước các câu trong 20 giây tới, từng câu một (mọi engine offline chung một hàng đợi).
/// - Tới giờ mà câu trước chưa đọc xong thì chờ; trễ quá `VideoDubbingSettings.maximumDelay` thì bỏ câu.
/// - Im lặng khi phim dừng, tắt tiếng, nhúng trang, hoặc TTS truyện đang đọc.
@MainActor
@Observable
final class VideoDubbingEngine {
    static let shared = VideoDubbingEngine()

    enum VoiceState: Equatable {
        case idle
        case preparing
        case ready(String)
        /// Chưa có giọng offline nào dùng được.
        case missing
        /// Giọng đã chọn lỗi liên tiếp.
        case failed
    }

    private(set) var settings = VideoDubbingSettings.load()
    private(set) var voiceState: VoiceState = .idle

    private static let lookAhead = 20.0
    private static let maximumFailures = 3

    @ObservationIgnored private var speaker: VideoDubbingSpeaker?
    @ObservationIgnored private var option: CloneSampleSynthesizer.Option?
    @ObservationIgnored private var observerToken: Any?
    @ObservationIgnored private var generation = -1
    /// Tăng ở mỗi lần bật / tắt / đổi giọng: câu tổng hợp dở của lượt cũ về sau thì bỏ.
    @ObservationIgnored private var runID = 0
    @ObservationIgnored private var voiceTask: Task<Void, Never>?
    @ObservationIgnored private var worker: Task<Void, Never>?
    @ObservationIgnored private var releaseTasks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var clips: [Int: VideoDubbingClip] = [:]
    @ObservationIgnored private var failedTexts = Set<String>()
    @ObservationIgnored private var failureStreak = 0
    @ObservationIgnored private var nextIndex = 0
    @ObservationIgnored private var lastSeconds: Double?
    @ObservationIgnored private var lastUptime: TimeInterval?

    private init() {}

    /// Chữ phụ đề nhường chỗ cho giọng đọc. Giọng chưa sẵn sàng thì vẫn hiện chữ.
    var hidesSubtitles: Bool {
        guard settings.isEnabled, settings.hidesSubtitles, case .ready = voiceState else { return false }
        return true
    }

    // MARK: - Bật / tắt

    func update(_ change: (inout VideoDubbingSettings) -> Void) {
        var next = settings
        change(&next)
        guard next != settings else { return }
        let previous = settings
        settings = next
        next.save()
        speaker?.setVolume(next.voiceVolume)
        if next.voiceOptionId != previous.voiceOptionId { stop() }
        if next.isEnabled != previous.isEnabled || next.voiceOptionId != previous.voiceOptionId { refresh() }
    }

    /// Phụ đề vừa nạp xong hoặc cài đặt đổi.
    func refresh() {
        let session = VideoPlaybackSession.shared
        guard settings.isEnabled, session.launch != nil, session.embedContent == nil, session.hasSubtitles else {
            stop()
            return
        }
        guard observerToken == nil || generation != session.loadGeneration else { return }
        stop()
        generation = session.loadGeneration
        speaker = VideoDubbingSpeaker(filmPlayer: session.player)
        let interval = CMTime(seconds: 0.1, preferredTimescale: 600)
        observerToken = session.player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            let seconds = time.seconds
            MainActor.assumeIsolated {
                self?.tick(seconds: seconds)
            }
        }
        prepareVoice()
    }

    /// Đổi tập / đóng phim / tắt thuyết minh. Idempotent.
    func stop() {
        guard observerToken != nil else { return }
        runID += 1
        if let observerToken { VideoPlaybackSession.shared.player.removeTimeObserver(observerToken) }
        observerToken = nil
        voiceTask?.cancel()
        voiceTask = nil
        speaker?.stop()
        speaker?.restoreFilmVolume()
        speaker = nil
        scheduleRelease()
        worker = nil
        option = nil
        clips = [:]
        failedTexts = []
        failureStreak = 0
        nextIndex = 0
        lastSeconds = nil
        lastUptime = nil
        voiceState = .idle
    }

    /// Phim vừa phát / dừng / chờ đệm: tick không chạy lúc phim đứng nên phải báo riêng.
    func playbackStateDidChange() {
        guard observerToken != nil, !canSpeak else { return }
        suspend()
    }

    // MARK: - Giọng

    private func prepareVoice() {
        voiceState = .preparing
        let run = runID
        voiceTask = Task { [weak self] in
            VideoDubbingVoices.reload()
            for attempt in 0..<4 {
                try? await Task.sleep(nanoseconds: 500_000_000)
                guard let self, !Task.isCancelled, self.runID == run else { return }
                let options = VideoDubbingVoices.ready()
                let wanted = self.settings.voiceOptionId
                // Giọng đã chọn chưa có trong danh mục ⇒ chờ thêm, tới lượt cuối mới lấy giọng khác.
                let isSettled = wanted.isEmpty ? !options.isEmpty : options.contains { $0.id == wanted }
                guard isSettled || attempt == 3 else { continue }
                guard let resolved = VideoDubbingVoices.resolve(id: wanted, in: options) else { break }
                self.useVoice(resolved)
                return
            }
            guard let self, self.runID == run else { return }
            self.voiceState = .missing
            AppLogger.shared.log("🎙️ [VideoDubbing] Chưa có giọng offline nào dùng được")
        }
    }

    private func useVoice(_ resolved: CloneSampleSynthesizer.Option) {
        releaseTasks.removeValue(forKey: resolved.engineTitle)?.cancel()
        option = resolved
        voiceState = .ready(resolved.label)
        AppLogger.shared.log("🎙️ [VideoDubbing] Thuyết minh bằng \(resolved.label), \(VideoPlaybackSession.shared.cues.count) dòng")
    }

    /// Nhả model sau 8 giây: sang tập kế hay đổi giọng cùng trình thì dùng tiếp, khỏi nạp lại (`useVoice` huỷ lượt nhả).
    private func scheduleRelease() {
        worker?.cancel()
        guard let option else { return }
        let pending = worker
        releaseTasks[option.engineTitle]?.cancel()
        releaseTasks[option.engineTitle] = Task { [weak self] in
            await pending?.value
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            guard !Task.isCancelled else { return }
            self?.releaseTasks[option.engineTitle] = nil
            CloneSampleSynthesizer.cleanUpAfterUse(option)
        }
    }

    // MARK: - Nhịp 0,1 giây

    private var canSpeak: Bool {
        let session = VideoPlaybackSession.shared
        return session.loadGeneration == generation && session.embedContent == nil && !session.isMuted
            && session.player.timeControlStatus == .playing && !TTSManager.shared.isPlaying
    }

    private func tick(seconds: Double) {
        guard observerToken != nil, seconds.isFinite else { return }
        guard canSpeak else {
            suspend()
            return
        }
        guard option != nil, let speaker else { return }
        let session = VideoPlaybackSession.shared
        let filmRate = Double(max(session.player.rate, 0.5))
        followSeek(seconds: seconds, filmRate: filmRate, cues: session.cues)
        speaker.resume()
        if !speaker.isBusy {
            speakDueCue(seconds: seconds, filmRate: filmRate, cues: session.cues, speaker: speaker)
        }
        updateFilmVolume(seconds: seconds, cues: session.cues, speaker: speaker)
        synthesizeAhead(seconds: seconds, filmRate: filmRate, cues: session.cues)
    }

    private func suspend() {
        speaker?.pause()
        lastUptime = nil
    }

    /// Người xem tua (hoặc tự bỏ qua mở đầu): bỏ câu đang đọc, đọc tiếp từ chỗ mới.
    private func followSeek(seconds: Double, filmRate: Double, cues: [VideoSubtitleCue]) {
        let uptime = ProcessInfo.processInfo.systemUptime
        defer {
            lastSeconds = seconds
            lastUptime = uptime
        }
        if let lastSeconds {
            let elapsed = lastUptime.map { (uptime - $0) * filmRate } ?? 0
            guard abs(seconds - lastSeconds - elapsed) > 1.2 else { return }
        }
        speaker?.stop()
        nextIndex = cues.firstIndex { $0.start >= seconds - 0.7 } ?? cues.count
        clips = clips.filter { $0.key >= nextIndex }
    }

    private func speakDueCue(seconds: Double, filmRate: Double, cues: [VideoSubtitleCue], speaker: VideoDubbingSpeaker) {
        while nextIndex < cues.count, cues[nextIndex].start <= seconds + 0.05 {
            let index = nextIndex
            let isTooLate = seconds - cues[index].start > VideoDubbingSettings.maximumDelay
            if !isTooLate, let text = VideoDubbingScript.text(at: index, in: cues), !failedTexts.contains(text) {
                // Chưa tổng hợp xong thì chờ tới khi quá trễ.
                guard let clip = clips[index], clip.text == text else { return }
                advance()
                let room = index + 1 < cues.count ? (cues[index + 1].start - seconds) / filmRate : .infinity
                if speaker.play(clip, rate: Self.speed(duration: clip.duration, room: room, filmRate: filmRate),
                                volume: settings.voiceVolume) { return }
                continue
            }
            advance()
        }
    }

    private func advance() {
        clips[nextIndex] = nil
        nextIndex += 1
    }

    /// Phim chạy nhanh thì trần tăng theo, tới mức tối đa 2× của `AVAudioPlayer`.
    private static func speed(duration: Double, room: Double, filmRate: Double) -> Double {
        let limit = min(2, VideoDubbingSettings.maximumSpeed * max(1, filmRate))
        guard room > 0.1 else { return limit }
        return min(max(1, duration / room), limit)
    }

    /// Hai câu sát nhau thì giữ tiếng phim nhỏ luôn, khỏi lên xuống liên tục.
    private func updateFilmVolume(seconds: Double, cues: [VideoSubtitleCue], speaker: VideoDubbingSpeaker) {
        let isNextClose = clips[nextIndex] != nil && nextIndex < cues.count && cues[nextIndex].start - seconds < 0.8
        speaker.setFilmVolume(speaker.isBusy || isNextClose ? settings.filmVolume : 1)
    }

    // MARK: - Tổng hợp trước

    private func synthesizeAhead(seconds: Double, filmRate: Double, cues: [VideoSubtitleCue]) {
        guard worker == nil, let option, failureStreak < Self.maximumFailures,
              let job = nextJob(seconds: seconds, horizon: seconds + Self.lookAhead * filmRate, cues: cues) else { return }
        let run = runID
        worker = Task { [weak self] in
            do {
                let clip = try await VideoDubbingClip.make(text: job.text, option: option)
                self?.finish(job, clip: clip, run: run)
            } catch {
                self?.fail(job, error: error, run: run)
            }
        }
    }

    private func nextJob(seconds: Double, horizon: Double, cues: [VideoSubtitleCue]) -> (index: Int, text: String)? {
        var index = nextIndex
        while index < cues.count, cues[index].start <= horizon {
            if cues[index].start >= seconds - 1,
               let text = VideoDubbingScript.text(at: index, in: cues),
               !failedTexts.contains(text), clips[index]?.text != text {
                return (index, text)
            }
            index += 1
        }
        return nil
    }

    private func finish(_ job: (index: Int, text: String), clip: VideoDubbingClip, run: Int) {
        guard run == runID else { return }
        worker = nil
        failureStreak = 0
        if job.index >= nextIndex { clips[job.index] = clip }
    }

    private func fail(_ job: (index: Int, text: String), error: Error, run: Int) {
        guard run == runID else { return }
        worker = nil
        failedTexts.insert(job.text)
        failureStreak += 1
        AppLogger.shared.log("❌ [VideoDubbing] Không đọc được một câu: \(error.localizedDescription)")
        if failureStreak >= Self.maximumFailures {
            voiceState = .failed
            speaker?.setFilmVolume(1)
        }
    }
}
