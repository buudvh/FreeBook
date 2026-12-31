import AVFoundation
import Foundation
import Observation

/// **Thử giọng** ở sheet chọn giọng chung của Siri / NghiTTS / tiện ích TTS: đọc một câu mẫu bằng đúng đường
/// tổng hợp của trình đọc rồi phát. Khuôn `VieNeuVoicePreviewPlayer` (VieNeu giữ player riêng của nó).
///
/// - Siri: `AVSpeechSynthesizer` riêng của player với giọng được chọn.
/// - NghiTTS: `TTSManager.nghiTTSService` — cùng `PiperSynthesisCoordinator`, **không** dựng ORT session thứ hai. Piper chỉ
///   giữ một session ⇒ thử giọng khác giọng trình đọc thì `finishSession()` nạp sẵn lại giọng của trình đọc.
/// - Tiện ích: `TTSManager.extService`
///   (cùng runtime JS dùng lâu dài của trình đọc), đường dẫn + cấu hình lấy từ bản ghi tiện ích.
/// - vtts: `VttsTTSService.shared` (cùng `PiperSynthesisCoordinator`, một runtime). Trình đọc không dùng vtts ⇒
///   `finishSession()` nhả runtime vừa nạp để thử (`TTSManager.releaseVttsRuntimeIfUnused`).
/// - Chặn khi truyện **đang phát** (`TTSManager.isPlaying`) — trả `.blockedByReader` để View báo bằng toast (Service không
///   gọi toast). Mỗi lúc một câu thử; bấm giọng khác ⇒ huỷ câu đang tổng hợp / dừng câu đang phát.
/// - Lỗi tổng hợp ⇒ `failureMessage` + `failureToken` tăng để View hiện toast.
@MainActor
@Observable
final class TTSVoicePreviewPlayer {
    static let shared = TTSVoicePreviewPlayer()

    /// Câu thử — một câu chung cho mọi giọng để nghe so được với nhau.
    nonisolated static let sampleText = "Xin chào, đây là giọng đọc thử."

    enum Request: Sendable {
        case siri(identifier: String)
        /// Id file model (`Voice.id`) — `PiperTTSService` tự đổi sang id ASCII, id đã là ASCII thì giữ nguyên.
        case nghi(voiceId: String)
        case ext(localPath: String, configJson: String, voiceId: String)
        /// `VttsVoice.id` (giọng có sẵn, hoặc `file:<tên file>` của giọng tự nhập).
        case vtts(voiceId: String)
        /// Một giọng ViPocket v2 (model phải đã tải).
        case vipocket(voiceId: String)
        /// Một giọng VietTiny (bundle 24 giọng phải đã tải).
        case viettiny(voiceId: String)
        /// Một giọng preset DongLao (`DongLaoVoiceCatalog.Voice.id`; model + giọng phải đã tải).
        case donglao(voiceId: String)
    }

    enum Phase: Equatable {
        case idle
        /// Đang tổng hợp câu thử của giọng có khoá này.
        case preparing(String)
        case playing(String)
    }

    enum StartResult {
        case started
        case blockedByReader
    }

    enum PreviewError: LocalizedError {
        case nghiUnavailable
        case vttsUnavailable
        case viPocketUnavailable
        case vietTinyUnavailable
        case dongLaoUnavailable

        var errorDescription: String? {
            switch self {
            case .nghiUnavailable: return "Chưa khởi tạo được engine NghiTTS."
            case .vttsUnavailable: return "Bản cài này chưa có dữ liệu vtts."
            case .viPocketUnavailable: return "Chưa tải model ViPocket."
            case .vietTinyUnavailable: return "Chưa tải bundle giọng VietTiny."
            case .dongLaoUnavailable: return "Chưa tải model hoặc giọng DongLao."
            }
        }
    }

    private(set) var phase: Phase = .idle
    private(set) var failureMessage = ""
    private(set) var failureToken = 0
    /// Giọng NghiTTS của câu thử gần nhất trong phiên sheet — `finishSession()` so với giọng trình đọc.
    @ObservationIgnored private var lastNghiVoiceId: String?
    /// Phiên sheet đã thử một giọng vtts — `finishSession()` nhả runtime nếu trình đọc không dùng vtts.
    @ObservationIgnored private var didPreviewVtts = false
    @ObservationIgnored private var didPreviewViPocket = false
    @ObservationIgnored private var didPreviewVietTiny = false
    @ObservationIgnored private var didPreviewDongLao = false

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var synthesizer: AVSpeechSynthesizer?
    @ObservationIgnored private var didActivateSession = false
    @ObservationIgnored private var finishDelegate: FinishDelegate?

    private init() {
        finishDelegate = FinishDelegate { [weak self] source in
            Task { @MainActor in self?.playbackDidFinish(source: source) }
        }
    }

    /// Giọng có khoá này đang tổng hợp hoặc đang phát câu thử.
    func isActive(_ key: String) -> Bool {
        switch phase {
        case .idle: return false
        case .preparing(let current), .playing(let current): return current == key
        }
    }

    @discardableResult
    func play(_ request: Request, key: String) -> StartResult {
        guard !TTSManager.shared.isPlaying else { return .blockedByReader }
        stop()
        AppLogger.shared.log("🎙️ [VoicePreview] Thử giọng \(key)")
        let operation: @Sendable () async throws -> Data
        switch request {
        case .siri(let identifier):
            speakWithSiri(identifier: identifier, key: key)
            return .started
        case .nghi(let voiceId):
            lastNghiVoiceId = voiceId
            guard let service = TTSManager.shared.nghiTTSService else {
                report(PreviewError.nghiUnavailable, key: key)
                return .started
            }
            // Theo mức Âm lượng của trình đọc (1.3.1294) — nhân ngoài main, ngay sau khi tổng hợp.
            operation = {
                let data = try await service.synthesize(text: Self.sampleText, voice: voiceId, speed: 1.0)
                return TTSPlaybackVolumeStage.apply(data, factor: TTSOfflineVolumeSettings.factor(for: .nghitts)).data
            }
        case .ext(let localPath, let configJson, let voiceId):
            let service = TTSManager.shared.extService
            operation = {
                // Đường này gọi thẳng service (không qua worker) ⇒ tự thử lại 2 lượt như trước 1.3.953.
                try await RemoteTTSAttemptPolicy.withRetry(maxAttempts: 2) {
                    try await service.synthesizeData(
                        text: Self.sampleText, voice: voiceId, localPath: localPath, configJson: configJson
                    )
                }
            }
        case .vtts(let voiceId):
            let service = VttsTTSService.shared
            guard service.isAvailable else {
                report(PreviewError.vttsUnavailable, key: key)
                return .started
            }
            didPreviewVtts = true
            operation = {
                let data = try await service.synthesize(
                    text: Self.sampleText, voice: voiceId, speed: 1.0, boundaryKind: .paragraphEnd,
                    priority: .demand, requestID: UUID(), synthesisKey: nil
                )
                return TTSPlaybackVolumeStage.apply(data, factor: TTSOfflineVolumeSettings.factor(for: .vtts)).data
            }
        case .vipocket(let voiceId):
            let service = ViPocketTTSService.shared
            guard service.isAvailable else {
                report(PreviewError.viPocketUnavailable, key: key)
                return .started
            }
            didPreviewViPocket = true
            operation = {
                let data = try await service.synthesize(
                    text: Self.sampleText, voice: voiceId, speed: 1.0,
                    boundaryKind: .paragraphEnd, priority: .demand,
                    requestID: UUID(), synthesisKey: nil
                )
                return TTSPlaybackVolumeStage.apply(data, factor: TTSOfflineVolumeSettings.factor(for: .vipocket)).data
            }
        case .viettiny(let voiceId):
            let service = VietTinyTTSService.shared
            guard service.isAvailable else {
                report(PreviewError.vietTinyUnavailable, key: key)
                return .started
            }
            didPreviewVietTiny = true
            operation = {
                let data = try await service.synthesize(
                    text: Self.sampleText, voice: voiceId, speed: 1.0,
                    boundaryKind: .paragraphEnd, priority: .demand,
                    requestID: UUID(), synthesisKey: nil
                )
                return TTSPlaybackVolumeStage.apply(data, factor: TTSOfflineVolumeSettings.factor(for: .viettiny)).data
            }
        case .donglao(let voiceId):
            let service = DongLaoTTSService.shared
            guard service.isAvailable else {
                report(PreviewError.dongLaoUnavailable, key: key)
                return .started
            }
            didPreviewDongLao = true
            operation = {
                let data = try await service.synthesize(
                    text: Self.sampleText, voice: voiceId, speed: 1.0,
                    boundaryKind: .paragraphEnd, priority: .demand,
                    requestID: UUID(), synthesisKey: nil
                )
                return TTSPlaybackVolumeStage.apply(data, factor: TTSOfflineVolumeSettings.factor(for: .donglao)).data
            }
        }
        phase = .preparing(key)
        task = Task { [weak self] in
            do {
                let data = try await operation()
                guard let self, !Task.isCancelled, self.phase == .preparing(key) else { return }
                try self.startPlayback(data, key: key)
            } catch is CancellationError {
                return
            } catch {
                guard let self, !Task.isCancelled, self.phase == .preparing(key) else { return }
                self.report(error, key: key)
            }
        }
        return .started
    }

    /// Dừng câu đang tổng hợp / đang phát (sheet đóng, bấm ■, bắt đầu tải…).
    func stop() {
        task?.cancel()
        task = nil
        player?.stop()
        player = nil
        if let synthesizer {
            // Gỡ delegate trước: `stopSpeaking` báo `didCancel`, không gỡ thì câu thử kế tiếp bị kết thúc oan.
            synthesizer.delegate = nil
            synthesizer.stopSpeaking(at: .immediate)
        }
        synthesizer = nil
        phase = .idle
        releaseSession()
    }

    /// Sheet chọn giọng đóng: dừng câu thử. Đã thử một giọng NghiTTS **khác** giọng trình đọc (Piper chỉ giữ một session,
    /// câu thử đã thay model) ⇒ nạp sẵn lại giọng trình đọc để đoạn đọc tiếp không phải chờ nạp model.
    func finishSession() {
        stop()
        defer {
            lastNghiVoiceId = nil
            didPreviewVtts = false
            didPreviewViPocket = false
            didPreviewVietTiny = false
            didPreviewDongLao = false
        }
        let tts = TTSManager.shared
        if didPreviewVtts { tts.releaseVttsRuntimeIfUnused(reason: "Đã thử giọng vtts") }
        if didPreviewViPocket { tts.releaseViPocketRuntimeIfUnused(reason: "Đã thử giọng ViPocket") }
        if didPreviewVietTiny { tts.releaseVietTinyRuntimeIfUnused(reason: "Đã thử giọng VietTiny") }
        if didPreviewDongLao { tts.releaseDongLaoRuntimeIfUnused(reason: "Đã thử giọng DongLao") }
        guard let previewed = lastNghiVoiceId, tts.tool == "nghitts",
              previewed.toASCIIID != tts.selectedVoice.toASCIIID else { return }
        AppLogger.shared.log("🎙️ [VoicePreview] Đã thử giọng NghiTTS \(previewed) — nạp lại giọng của trình đọc")
        tts.scheduleNghiWarmUp()
    }

    // MARK: - Nội bộ

    private func speakWithSiri(identifier: String, key: String) {
        activateSession()
        let newSynthesizer = AVSpeechSynthesizer()
        newSynthesizer.delegate = finishDelegate
        let utterance = AVSpeechUtterance(string: Self.sampleText)
        utterance.voice = AVSpeechSynthesisVoice(identifier: identifier) ?? AVSpeechSynthesisVoice(language: "vi-VN")
        synthesizer = newSynthesizer
        phase = .playing(key)
        newSynthesizer.speak(utterance)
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

    private func report(_ error: Error, key: String) {
        phase = .idle
        releaseSession()
        failureMessage = "Thử giọng thất bại: \(error.localizedDescription)"
        failureToken += 1
        AppLogger.shared.log("❌ [VoicePreview] Thử giọng \(key) lỗi: \(error.localizedDescription)")
    }

    /// Chỉ kết thúc khi đúng player / synthesizer đang giữ câu thử báo xong — báo trễ của câu cũ thì bỏ qua.
    private func playbackDidFinish(source: ObjectIdentifier) {
        guard case .playing = phase else { return }
        let current = player.map { ObjectIdentifier($0) } ?? synthesizer.map { ObjectIdentifier($0) }
        guard current == source else { return }
        player = nil
        synthesizer = nil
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
            AppLogger.shared.log("❌ [VoicePreview] Không giành được AVAudioSession: \(error.localizedDescription)")
        }
    }

    /// Trả phiên khi **không ai khác giữ** nó — cùng luật `VieNeuVoicePreviewPlayer.releaseSession`: TTS đang có phiên (kể
    /// cả chỉ tạm dừng vì mở Cài đặt TTS) là chủ phiên, tắt ở đây là đóng Cài đặt xong mất tiếng / mất màn khoá.
    private func releaseSession() {
        guard didActivateSession else { return }
        didActivateSession = false
        let tts = TTSManager.shared
        guard !tts.isPlaying, tts.playingBookId.isEmpty, !tts.isAudioSessionConfigured,
              !VideoNativePlaybackFlag.isPlaying, !AudioPlaybackFlag.isPlaying else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Delegate của `AVAudioPlayer` / `AVSpeechSynthesizer` cần `NSObject` — tách khỏi lớp `@Observable`. Báo kèm danh
    /// tính nguồn để player bỏ qua báo trễ của câu thử cũ.
    private final class FinishDelegate: NSObject, AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
        private let onFinish: (ObjectIdentifier) -> Void

        init(onFinish: @escaping (ObjectIdentifier) -> Void) {
            self.onFinish = onFinish
        }

        func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
            onFinish(ObjectIdentifier(player))
        }

        func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
            onFinish(ObjectIdentifier(synthesizer))
        }

        func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
            onFinish(ObjectIdentifier(synthesizer))
        }
    }
}
