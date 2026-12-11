import AVFoundation
import Foundation
import Observation

/// **Thử giọng** VieNeu ở sheet chọn giọng (1.3.900): tổng hợp một câu mẫu bằng đúng engine của giọng (Nano / Turbo, cùng
/// đường tổng hợp với trình đọc) rồi phát. Khuôn nút ▶ cũ của màn "Giọng của tôi".
///
/// - Chặn khi truyện **đang phát** (`TTSManager.isPlaying`) — không chặn khi chỉ còn widget: Cài đặt TTS đã tạm dừng đọc,
///   chặn theo widget là lần nào cũng bị chặn. Trả `.blockedByReader` để View báo bằng toast (Service không gọi toast).
/// - Mỗi lúc một câu thử; bấm giọng khác ⇒ huỷ câu đang tổng hợp / dừng câu đang phát.
/// - Lỗi tổng hợp ⇒ `failureMessage` + `failureToken` tăng để View hiện toast.
@MainActor
@Observable
final class VieNeuVoicePreviewPlayer {
    static let shared = VieNeuVoicePreviewPlayer()

    /// Câu thử — một câu chung cho mọi giọng (Nano lẫn Turbo) để nghe so được với nhau.
    /// `nonisolated`: đọc trong `synthesize` (hàm `nonisolated`, chạy ngoài main).
    nonisolated static let sampleText = "Xin chào, đây là bản thử giọng đọc VieNeu-TTS."

    enum Phase: Equatable {
        case idle
        /// Đang tổng hợp câu thử của giọng có khoá này (`VieNeuVoiceSelection.key`).
        case preparing(String)
        case playing(String)
    }

    enum StartResult {
        case started
        case blockedByReader
    }

    enum PreviewError: LocalizedError {
        case engineUnavailable

        var errorDescription: String? { "Không dựng được engine VieNeu." }
    }

    private(set) var phase: Phase = .idle
    private(set) var failureMessage = ""
    private(set) var failureToken = 0
    /// Model của câu thử gần nhất trong phiên sheet — `finishSession()` so với model trình đọc.
    @ObservationIgnored private var lastPreviewModel: VieNeuModelChoice?

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var didActivateSession = false
    @ObservationIgnored private var finishDelegate: FinishDelegate?

    private init() {
        finishDelegate = FinishDelegate { [weak self] in
            Task { @MainActor in self?.playbackDidFinish() }
        }
    }

    /// Giọng này đang tổng hợp hoặc đang phát câu thử.
    func isActive(_ key: String) -> Bool {
        switch phase {
        case .idle: return false
        case .preparing(let current), .playing(let current): return current == key
        }
    }

    @discardableResult
    func play(_ selection: VieNeuVoiceSelection) -> StartResult {
        guard !TTSManager.shared.isPlaying else { return .blockedByReader }
        stop()
        let key = selection.key
        lastPreviewModel = selection.model
        phase = .preparing(key)
        AppLogger.shared.log("🎙️ [VieNeuPreview] Thử giọng \(key)")
        task = Task { [weak self] in
            do {
                // Theo mức Âm lượng của VieNeu (1.3.1285; câu thử ngắn ⇒ nhân trên main không đáng kể).
                let raw = try await Self.synthesize(selection)
                let data = TTSPlaybackVolumeStage.apply(raw, factor: TTSOfflineVolumeSettings.factor(for: .vieneu)).data
                guard let self, !Task.isCancelled, self.phase == .preparing(key) else { return }
                try self.startPlayback(data, key: key)
            } catch is CancellationError {
                return
            } catch {
                guard let self, !Task.isCancelled, self.phase == .preparing(key) else { return }
                self.phase = .idle
                self.failureMessage = "Thử giọng thất bại: \(error.localizedDescription)"
                self.failureToken += 1
                AppLogger.shared.log("❌ [VieNeuPreview] Thử giọng \(key) lỗi: \(error.localizedDescription)")
            }
        }
        return .started
    }

    /// Dừng câu đang tổng hợp / đang phát (sheet đóng, bấm ■, bắt đầu thu âm…).
    func stop() {
        task?.cancel()
        task = nil
        player?.stop()
        player = nil
        phase = .idle
        releaseSession()
    }

    /// Sheet chọn giọng đóng: dừng câu thử. Câu thử đã chạy model **khác** model của trình đọc (vd thử giọng Turbo khi trình
    /// đọc là Nano: engine Turbo nhả Nano trước mỗi lượt) ⇒ nạp sẵn lại engine của trình đọc — `prepare` của nó nhả model
    /// kia — để đoạn đọc tiếp không phải chờ nạp model và hai model không cùng nằm trong RAM. Trình đọc không phải VieNeu
    /// ⇒ nhả engine vừa nạp để thử (1.3.972). Luật ở `TTSManager.restoreVieNeuEngines`.
    func finishSession() {
        stop()
        defer { lastPreviewModel = nil }
        guard let model = lastPreviewModel else { return }
        TTSManager.shared.restoreVieNeuEngines(afterUsing: model, reason: "thử giọng")
    }

    // MARK: - Nội bộ

    /// Cùng engine với trình đọc (`synthesizeWithDuration`, ưu tiên `.demand`). Hàm `nonisolated` ⇒ chạy ngoài main.
    private nonisolated static func synthesize(_ selection: VieNeuVoiceSelection) async throws -> Data {
        switch selection.model {
        case .nano:
            guard let service = VieNeuTTSService.shared else { throw PreviewError.engineUnavailable }
            if !service.isPrepared { try await service.prepare(voice: selection.voiceId) }
            return try await service.synthesizeWithDuration(
                text: sampleText, voice: selection.voiceId, speed: 1.0, boundaryKind: .paragraphEnd, priority: .demand
            ).data
        case .turbo:
            guard let service = VieNeuTurboTTSService.shared else { throw PreviewError.engineUnavailable }
            return try await service.synthesizeWithDuration(
                text: sampleText, voice: selection.voiceId, speed: 1.0, boundaryKind: .paragraphEnd, priority: .demand
            ).data
        }
    }

    private func startPlayback(_ data: Data, key: String) throws {
        activateSession()
        let newPlayer = try AVAudioPlayer(data: data)
        newPlayer.delegate = finishDelegate
        newPlayer.prepareToPlay()
        newPlayer.play()
        player = newPlayer
        phase = .playing(key)
    }

    private func playbackDidFinish() {
        guard case .playing = phase else { return }
        player = nil
        phase = .idle
        releaseSession()
    }

    /// `.playback` để câu thử nghe được cả khi gạt im lặng.
    private func activateSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
            didActivateSession = true
        } catch {
            AppLogger.shared.log("❌ [VieNeuPreview] Không giành được AVAudioSession: \(error.localizedDescription)")
        }
    }

    /// Trả phiên khi **không ai khác giữ** nó. TTS đang có phiên — kể cả chỉ tạm dừng vì mở Cài đặt TTS — là chủ phiên
    /// (`isAudioSessionConfigured` vẫn `true`, `resume()` không bật lại phiên) ⇒ tắt ở đây là đóng Cài đặt xong mất tiếng /
    /// mất màn khoá. Khi đó để nguyên — `TTSManager` tự tắt phiên khi dừng hẳn.
    private func releaseSession() {
        guard didActivateSession else { return }
        didActivateSession = false
        let tts = TTSManager.shared
        guard !tts.isPlaying, tts.playingBookId.isEmpty, !tts.isAudioSessionConfigured,
              !VideoNativePlaybackFlag.isPlaying, !AudioPlaybackFlag.isPlaying else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// `AVAudioPlayerDelegate` cần `NSObject` — tách khỏi lớp `@Observable`.
    private final class FinishDelegate: NSObject, AVAudioPlayerDelegate {
        private let onFinish: () -> Void

        init(onFinish: @escaping () -> Void) {
            self.onFinish = onFinish
        }

        func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
            onFinish()
        }
    }
}
