import Foundation

/// Trình đọc **VietTiny-TTS v0.6.1 (Offline)** — `LocalTTSEngine` cho `tool == "viettiny"`.
/// Model int8 + rhythm + letters, 24 giọng song ngữ Việt–Anh trong một gói zip ~7,0 MB,
/// 24 kHz (G2P JS gốc chạy JavaScriptCore, chọn tiếng theo câu, câu Anh lấy nhịp Anh).
///
/// Cùng hợp đồng NghiTTS / VieNeu / vtts / ViPocket / DongLao: qua
/// `PiperSynthesisCoordinator` (4 mức ưu tiên, gộp theo `synthesisKey`, mỗi lúc một lượt),
/// chữ qua `OfflineTTSTextPipeline` profile `.vietTiny` ở tầng service (giọng dự phòng
/// nhận chữ gốc), khoảng lặng đuôi theo `boundaryKind`
/// (`VieNeuTTSEngine.pauseSeconds(for:)`), WAV PCM16 mono, RTF ghi `TTSEngineRTFStore`.
///
/// Tốc độ: model không có tham số tốc độ gốc ⇒ WAV luôn 1,0×, `speed` chỉ để log; trình
/// phát kéo theo tốc độ nghe (khuôn DongLao — `TTSManager.localPlaybackRate` trả thẳng
/// `speed` cho tool này ở nhánh mặc định).
final class VietTinyTTSService: LocalTTSEngine, @unchecked Sendable {
    static let shared = VietTinyTTSService()

    static let tool = VietTinyModelStore.tool

    private let engine = VietTinyEngine()

    private init() {}

    var isAvailable: Bool { VietTinyModelStore.isInstalled }

    var engineStatus: String {
        "VietTiny-TTS v0.6.1 (int8 + rhythm, 24 giọng Việt + Anh, 24 kHz, CPU 1 luồng)"
    }

    let textProfile: OfflineTTSTextProfile = .vietTiny

    func prepare(voice: String) async throws {
        // Nạp session là việc đồng bộ nặng và có caller thừa hưởng MainActor (nạp sẵn giọng
        // dự phòng) ⇒ đưa ra hàng đợi nền, không `Task.detached` (huỷ không truyền vào
        // detached). Huỷ giữa lúc nạp: chờ nạp xong rồi ném CancellationError ở chốt dưới.
        try Task.checkCancellation()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            DispatchQueue.global(qos: .userInitiated).async { [engine] in
                do {
                    try engine.prepare()
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
        try Task.checkCancellation()
    }

    /// Nhả session + G2P khi trình đọc rời VietTiny (và không làm giọng dự phòng).
    /// Không chặn main — xem `VietTinyEngine.release()`.
    func releaseRuntime() {
        engine.release()
    }

    /// Chờ nhả session xong rồi mới trả — đường xoá file model dùng bản này.
    func releaseRuntimeAndWait() async {
        await engine.releaseAndWait()
    }

    func synthesize(
        text: String,
        voice: String,
        speed: Double,
        boundaryKind: TTSBoundaryKind = .paragraphEnd,
        priority: SynthesisPriority = .demand,
        requestID: UUID = UUID(),
        synthesisKey: String? = nil
    ) async throws -> Data {
        try await synthesizeWithDuration(
            text: text,
            voice: voice,
            speed: speed,
            boundaryKind: boundaryKind,
            priority: priority,
            requestID: requestID,
            synthesisKey: synthesisKey
        ).data
    }

    func synthesizeWithDuration(
        text: String,
        voice: String,
        speed: Double,
        boundaryKind: TTSBoundaryKind = .paragraphEnd,
        priority: SynthesisPriority = .demand,
        requestID: UUID = UUID(),
        synthesisKey: String? = nil
    ) async throws -> (data: Data, pcmDuration: Double, queueWaitMs: Double, synthesisMs: Double) {
        let resolvedVoice = VietTinyModelStore.resolvedVoice(id: voice)
        let effectiveKey = synthesisKey ?? Self.makeDefaultSynthesisKey(
            text: text, voice: resolvedVoice, boundaryKind: boundaryKind
        )
        let payload = try await PiperSynthesisCoordinator.shared.enqueuePayload(
            priority: priority,
            requestID: requestID,
            synthesisKey: effectiveKey
        ) { [weak self] in
            guard let self else { throw CancellationError() }
            return try await self.executeInternalSynthesis(
                text: text, voice: resolvedVoice, speed: speed, boundaryKind: boundaryKind
            )
        }
        return (
            data: payload.data,
            pcmDuration: payload.pcmDuration,
            queueWaitMs: payload.queueWaitMs,
            synthesisMs: payload.synthesisMs
        )
    }

    private func executeInternalSynthesis(
        text: String,
        voice: VietTinyModelStore.Voice,
        speed: Double,
        boundaryKind: TTSBoundaryKind
    ) async throws -> PiperSynthesisPayload {
        if PiperTTSService.isUnspeakable(text) { return Self.silencePayload(text: text) }
        guard isAvailable else {
            AppLogger.shared.log("❌ [VietTiny] Chưa tải đủ gói model")
            throw VietTinyEngine.Failure.modelMissing
        }
        let prepared = await OfflineTTSTextPipeline.prepare(text, profile: textProfile)
        try Task.checkCancellation()
        // Đoạn rỗng sau pipeline (chỉ sound-tag / URL / ký hiệu) ⇒ im lặng như Piper.
        if PiperTTSService.isUnspeakable(prepared.text) { return Self.silencePayload(text: text) }

        let started = ProcessInfo.processInfo.systemUptime
        // Không `Task.detached`: detached không thừa hưởng huỷ của lượt tổng hợp nên bấm
        // dừng / tạm dừng vẫn chạy hết đoạn. Chạy thẳng trên task của coordinator như
        // ViPocket — `Task.checkCancellation()` giữa passage/vòng chunk cắt được.
        let output = try engine.synthesize(prepared: prepared, voice: voice)
        let sampleRate = VietTinyModelStore.sampleRate
        // WAV luôn 1,0× (tốc độ để trình phát) ⇒ khoảng lặng đuôi không chia tốc độ.
        let pause = VieNeuTTSEngine.pauseSeconds(for: boundaryKind)
        var samples = output.samples
        let speechSeconds = Double(samples.count) / Double(sampleRate)
        samples.append(contentsOf: repeatElement(
            Float(0), count: Int(Double(sampleRate) * pause)
        ))
        let synthesisMs = (ProcessInfo.processInfo.systemUptime - started) * 1_000
        let pcmDuration = Double(samples.count) / Double(sampleRate)
        TTSEngineRTFStore.shared.record(
            text: text, synthesisMs: synthesisMs, speechSeconds: speechSeconds
        )
        Self.logChunk(
            text: text, voice: voice, output: output, synthesisMs: synthesisMs,
            speechSeconds: speechSeconds, speed: speed, pause: pause,
            dictionaryHits: prepared.dictionaryHits,
            japaneseEnabled: prepared.japaneseEnabled,
            boundaryKind: boundaryKind
        )
        return PiperSynthesisPayload(
            data: WAVEncoder.encodePCM16(samples: samples, sampleRate: sampleRate, channels: 1),
            pcmDuration: pcmDuration,
            speechDuration: speechSeconds,
            synthesisMs: synthesisMs
        )
    }

    private static func logChunk(
        text: String,
        voice: VietTinyModelStore.Voice,
        output: VietTinyEngine.Output,
        synthesisMs: Double,
        speechSeconds: Double,
        speed: Double,
        pause: Double,
        dictionaryHits: Int?,
        japaneseEnabled: Bool,
        boundaryKind: TTSBoundaryKind
    ) {
        let rtf = speechSeconds > 0.001
            ? String(format: "%.3f", synthesisMs / 1_000 / speechSeconds) : "—"
        let fields: [String] = [
            "voice=\(voice.id)",
            "chars=\(text.count)",
            "sentences=\(output.sentenceCount)",
            "passages=\(output.passageCount)",
            "learned=\(output.learnedCount)",
            String(format: "synthMs=%.0f", synthesisMs),
            String(format: "audio=%.2fs", speechSeconds),
            String(format: "speed=%.2f", speed),
            String(format: "pause=%.2fs", pause),
            "jp=\(japaneseEnabled ? "on" : "off")",
            "dict=\(dictionaryHits.map(String.init) ?? "off")",
            "RTF=\(rtf)",
            "boundary=\(boundaryKind.rawValue)",
            "thermal=\(ProcessInfo.processInfo.thermalState.rawValue)"
        ]
        AppLogger.shared.log("🗣️ [VietTiny] Đoạn: " + fields.joined(separator: " "))
    }

    private static func silencePayload(text: String) -> PiperSynthesisPayload {
        let spec = PiperTTSService.makeSilenceSpec(
            text: text, speed: 1.0, sampleRate: VietTinyModelStore.sampleRate
        )
        let data = WAVEncoder.encodePCM16(
            samples: spec.samples, sampleRate: spec.sampleRate, channels: 1
        )
        return PiperSynthesisPayload(
            data: data, pcmDuration: spec.pcmDuration, speechDuration: 0
        )
    }

    /// Key mặc định khuôn `auto-<digest>`, tiền tố `viettiny` ⇒ không trùng khoá engine
    /// khác. Không kèm tốc độ: WAV luôn 1,0× nên đổi tốc độ nghe không cần tổng hợp lại.
    private static func makeDefaultSynthesisKey(
        text: String,
        voice: VietTinyModelStore.Voice,
        boundaryKind: TTSBoundaryKind
    ) -> String {
        let raw = "viettiny-v0.6.1|\(voice.id)|\(boundaryKind.rawValue)|\(text)"
        var hash: UInt64 = 5381
        for byte in raw.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        return "auto-\(String(hash, radix: 16))"
    }
}
