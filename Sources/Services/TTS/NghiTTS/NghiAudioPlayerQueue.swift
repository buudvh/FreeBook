import AVFoundation
import Foundation

@MainActor
final class NghiAudioPlayerQueue: NSObject, AVAudioPlayerDelegate {
    struct Item: Equatable, Sendable {
        let paragraphIndex: Int
        let playbackId: String
    }

    enum QueueState: Equatable, Sendable {
        case idle
        case playing(current: Item)
        case prepared(current: Item, next: Item)
        case paused(current: Item, next: Item?, wasScheduled: Bool)
        case waitingForSynthesis(currentParentIndex: Int)
    }

    enum QueueError: LocalizedError {
        case playbackFailed
        case preparationFailed

        var errorDescription: String? {
            switch self {
            case .playbackFailed:
                return "AVAudioPlayer could not start playback."
            case .preparationFailed:
                return "AVAudioPlayer could not prepare audio for playback."
            }
        }
    }

    var onTransition: ((Item) -> Void)?
    var onFinished: ((Item, Bool) -> Void)?


    private(set) var currentItem: Item?
    private(set) var nextItem: Item?
    private(set) var state: QueueState = .idle

    private(set) var currentPlayer: AVAudioPlayer?
    private var nextPlayer: AVAudioPlayer?
    private var nextIsScheduled = false
    private var playbackRate: Float = 1.0
    /// ms từ lúc player cũ báo phát xong (delegate) tới khi `play()` của player kế đã gọi — lần bàn giao gần nhất; log
    /// `NghiHandoff … delayMs=` (1.3.1035, đo chỗ vtts "vấp" giữa hai đoạn: main kẹt lúc đó ⇒ hở tiếng).
    private(set) var lastHandoffDelayMs: Double?
    /// Hệ số nhỏ dần của hẹn giờ tắt (`TTSManager+SleepFade`, ≤ 1): áp lên cả player đang phát lẫn player kế, player tạo mới
    /// nhận luôn (`makePlayer`). Là `AVAudioPlayer.volume` — giảm thêm trên tiếng đã nhân mức Âm lượng, không thay bước đó.
    private(set) var fadeVolume: Float = 1

    var isPlaying: Bool {
        currentPlayer?.isPlaying == true
    }

    var isPaused: Bool {
        if case .paused = state { return true }
        return false
    }

    var isWaitingForSynthesis: Bool {
        if case .waitingForSynthesis = state { return true }
        return false
    }

    var hasPreparedNext: Bool {
        nextPlayer != nil
    }

    var effectivePlaybackRate: Double {
        Double(currentPlayer?.rate ?? playbackRate)
    }

    var preparedNextDuration: Double? {
        guard let nextPlayer else { return nil }
        return nextPlayer.duration / max(0.01, Double(nextPlayer.rate))
    }

    func markWaitingForSynthesis(currentParentIndex: Int) {
        state = .waitingForSynthesis(currentParentIndex: currentParentIndex)
    }

    func start(
        data: Data,
        item: Item,
        rate: Double
    ) throws {
        stop()
        playbackRate = clampedRate(rate)

        let player = try makePlayer(data: data)
        currentPlayer = player
        currentItem = item
        state = .playing(current: item)

        guard player.play() else {
            stop()
            throw QueueError.playbackFailed
        }
    }

    func prepareNext(
        data: Data,
        item: Item
    ) throws {
        if nextItem == item, nextPlayer != nil {
            return
        }

        if nextIsScheduled || nextPlayer?.isPlaying == true {
            return
        }

        discardNext()

        let player = try makePlayer(data: data)
        nextPlayer = player
        nextItem = item
        if let currentItem {
            state = .prepared(current: currentItem, next: item)
        }
        scheduleNextIfPossible()
    }

    func pause() {
        let wasScheduled = nextIsScheduled
        currentPlayer?.pause()
        if nextIsScheduled {
            nextPlayer?.stop()
            nextIsScheduled = false
            nextPlayer?.prepareToPlay()
        }
        if let currentItem {
            state = .paused(current: currentItem, next: nextItem, wasScheduled: wasScheduled)
        } else {
            state = .idle
        }
    }

    @discardableResult
    func resume() -> Bool {
        guard let currentPlayer else { return false }
        guard currentPlayer.play() else { return false }
        if let currentItem {
            if let nextItem {
                state = .prepared(current: currentItem, next: nextItem)
            } else {
                state = .playing(current: currentItem)
            }
        }
        scheduleNextIfPossible()
        return true
    }

    func updateRate(_ rate: Double) {
        let newRate = clampedRate(rate)
        // Kéo slider tốc độ bắn rất nhiều event, phần lớn là cùng một giá trị sau khi clamp. Không có
        // cửa này thì mỗi event đều `stop()` + `prepareToPlay()` + schedule lại nextPlayer giữa lúc
        // đang phát — đúng loại việc gây giật ở biên đoạn.
        guard newRate != playbackRate else { return }
        playbackRate = newRate
        // `self.`: tham số `rate` của hàm này che hàm `rate(for:)`.
        if let currentPlayer { currentPlayer.rate = self.rate(for: currentPlayer) }
        if let nextPlayer { nextPlayer.rate = self.rate(for: nextPlayer) }

        if nextIsScheduled {
            // Hủy schedule cũ trên hardware nhưng GIỮ NGUYÊN instance nextPlayer
            nextPlayer?.stop()
            nextIsScheduled = false
            nextPlayer?.prepareToPlay()
        }

        scheduleNextIfPossible()
    }

    func stop() {
        currentPlayer?.stop()
        currentPlayer?.delegate = nil
        currentPlayer = nil
        currentItem = nil
        state = .idle
        discardNext(force: true)
    }

    func clearPreparedNext() {
        discardNext(force: true)
    }

    /// Đặt hệ số nhỏ dần cho mọi player của hàng đợi; `ramp` > 0 ⇒ player đang phát trượt dần tới mức mới.
    func setFadeVolume(_ volume: Float, ramp: TimeInterval) {
        fadeVolume = volume
        if let currentPlayer { Self.applyFadeVolume(volume, to: currentPlayer, ramp: ramp) }
        if let nextPlayer { Self.applyFadeVolume(volume, to: nextPlayer, ramp: ramp) }
    }

    /// Dùng chung với trình phát online của `TTSManager`. Player không phát (tạm dừng / chờ bàn giao) ⇒ gán thẳng.
    static func applyFadeVolume(_ volume: Float, to player: AVAudioPlayer, ramp: TimeInterval) {
        if ramp > 0, player.isPlaying {
            player.setVolume(volume, fadeDuration: ramp)
        } else {
            player.volume = volume
        }
    }

    private func makePlayer(data: Data) throws -> AVAudioPlayer {
        let player = try AVAudioPlayer(data: data)
        player.delegate = self
        player.enableRate = true
        player.rate = rate(for: player)
        player.volume = fadeVolume
        guard player.prepareToPlay() else {
            player.delegate = nil
            throw QueueError.preparationFailed
        }
        return player
    }

    /// Tốc độ phát của **một** player: tốc độ chung × hệ số riêng của đoạn. Hệ số ≠ 1 chỉ khi giọng Nano đang đọc lai và
    /// đoạn là Turbo (48 kHz, tổng hợp 1×) — nhân "Tốc độ tổng hợp" của Nano cho hai giọng cùng nhịp
    /// (`VieNeuHybridRouting.playbackRateFactor`, 1.3.934).
    private func rate(for player: AVAudioPlayer) -> Float {
        let factor = VieNeuHybridRouting.playbackRateFactor(sampleRate: player.format.sampleRate)
        return factor == 1 ? playbackRate : clampedRate(Double(playbackRate * factor))
    }

    /// KHÔNG còn pre-schedule đoạn kế bằng `play(atTime:)` (1.3.441) — xem CHANGELOG.
    ///
    /// Lý do: `AVAudioPlayer.duration` / `currentTime` / `deviceCurrentTime` ước lượng lệch nên
    /// `startTime` tính ra có thể rơi **trước** khi đoạn hiện tại kết thúc ⇒ hai đoạn phát song song
    /// (chồng tiếng); ở biên cắt giữa cụm từ (vd "chân tướng" → "…chân" | "tướng…") đuôi âm tiết cuối
    /// bị nghe **chồng** lên đầu đoạn kế (người dùng nghe thành nói lắp "chân chân tướng"). Thay vào đó
    /// giữ `nextPlayer` ở `prepareToPlay()`; bàn giao do `audioPlayerDidFinishPlaying`
    /// → `promoteNextAfterCurrentFinished` → `play()` đảm nhiệm (gap chỉ bằng độ trễ delegate, thường
    /// bị che bởi khoảng lặng ranh giới).
    ///
    /// Giữ hàm (rỗng) + các call site để thay đổi tối thiểu; cụm máy móc `.scheduled`/`onScheduleHandoff`
    /// nay không bao giờ kích hoạt (sẽ gỡ ở lượt sau — "B").
    private func scheduleNextIfPossible() {}

    private func discardNext(force: Bool = false) {
        if !force && (nextIsScheduled || nextPlayer?.isPlaying == true) {
            return
        }
        nextPlayer?.stop()
        nextPlayer?.delegate = nil
        nextPlayer = nil
        nextItem = nil
        nextIsScheduled = false
        if let currentItem {
            state = .playing(current: currentItem)
        } else {
            state = .idle
        }
    }

    private func promoteNextAfterCurrentFinished() -> Item? {
        guard let nextPlayer, let nextItem else {
            currentPlayer = nil
            currentItem = nil
            state = .idle
            return nil
        }

        currentPlayer?.delegate = nil
        currentPlayer = nextPlayer
        currentItem = nextItem
        self.nextPlayer = nil
        self.nextItem = nil
        nextIsScheduled = false
        state = .playing(current: nextItem)

        if currentPlayer?.isPlaying != true {
            _ = currentPlayer?.play()
        }

        return currentItem
    }

    /// Kẹp tốc độ phát về dải hợp lệ — dải lấy từ `TTSSpeedPolicy` để UI và engine **không thể**
    /// lệch nhau. Trước đây hàm này tự chặn ở 2,0× trong khi UI cho kéo tới 5,0×, nên phần
    /// 2,0–5,0× là khoảng chết: người dùng kéo nhưng tai không nghe thấy gì khác, không cảnh báo.
    private func clampedRate(_ rate: Double) -> Float {
        Float(TTSSpeedPolicy.clampPlayback(rate))
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finishedAt = ProcessInfo.processInfo.systemUptime
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            if player === self.currentPlayer {
                let finishedItem = self.currentItem
                let promotedItem = self.promoteNextAfterCurrentFinished()

                if let promotedItem {
                    self.lastHandoffDelayMs = (ProcessInfo.processInfo.systemUptime - finishedAt) * 1_000
                    self.onTransition?(promotedItem)
                } else if let finishedItem {
                    self.onFinished?(finishedItem, flag)
                }
                return
            }

            if player === self.nextPlayer, let nextItem = self.nextItem {
                self.onFinished?(nextItem, flag)
                self.discardNext()
            }
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            // Ghi một lần cho mỗi player: player đã bị gỡ (lỗi trước đó của chính nó) thì không ghi lại.
            if player === self.currentPlayer, let currentItem = self.currentItem {
                AppLogger.shared.log("❌ [NghiQueue] Lỗi giải mã đoạn đang phát \(currentItem.paragraphIndex) id=\(currentItem.playbackId) \(TTSManager.describeFailedPlayer(player, error: error))")
                self.onFinished?(currentItem, false)
                self.stop()
            } else if player === self.nextPlayer, let nextItem = self.nextItem {
                AppLogger.shared.log("❌ [NghiQueue] Lỗi giải mã đoạn kế \(nextItem.paragraphIndex) id=\(nextItem.playbackId) \(TTSManager.describeFailedPlayer(player, error: error))")
                self.onFinished?(nextItem, false)
                self.discardNext()
            }
        }
    }
}
