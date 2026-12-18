import Foundation

/// Trình đọc **ViPocket-TTS v1 (Offline)** — `LocalTTSEngine` cho `tool == "vipocket"`.
/// Model MB-iSTFT-VITS ~10,4M tham số, một giọng cố định, 24 kHz, đọc tiếng Việt + tiếng Anh /
/// câu trộn (frontend chọn ngôn ngữ từng từ, homograph theo ngữ cảnh ±2 từ). Nhẹ nhất trong các
/// trình đọc offline: fp16 1 luồng RTF 0,064 trên máy phát triển — tiếng đỡ dở hơn int8 (1.3.1378) nhưng 1,5× vẫn mất chữ nên thử fp32 (1.3.1379).
///
/// Cùng hợp đồng NghiTTS / VieNeu / vtts: qua `PiperSynthesisCoordinator` (4 mức ưu tiên, gộp theo
/// `synthesisKey`, mỗi lúc một lượt), chữ qua `OfflineTTSTextPipeline` profile `.viPocket` ở tầng
/// service (giọng dự phòng nhận chữ gốc), khoảng lặng đuôi theo `boundaryKind`
/// (`VieNeuTTSEngine.pauseSeconds(for:)`), WAV PCM16 mono, RTF ghi `TTSEngineRTFStore`.
///
/// Tốc độ: `speed` là tốc độ **tạo tiếng** (`TTSManager.localSynthesisSpeed` trả tốc độ nghe kẹp
/// 1,0–2,0 cho ViPocket) ⇒ `length_scale = 1/speed`; trình phát chỉ kéo phần vượt. Dưới 1,0× tạo
/// tiếng 1× rồi trình phát kéo chậm.
final class ViPocketTTSService: LocalTTSEngine, @unchecked Sendable {
    static let shared = ViPocketTTSService()

    static let tool = ViPocketModelStore.tool
    static let nativeSpeedRange: ClosedRange<Double> = 1.0...2.0

    private let engine = ViPocketEngine()

    private init() {}

    var isAvailable: Bool { ViPocketModelStore.isInstalled }

    var engineStatus: String {
        "ViPocket-TTS v1 (VITS fp32, Việt + Anh, 24 kHz, CPU 1 luồng)"
    }

    let textProfile: OfflineTTSTextProfile = .viPocket

    func prepare(voice: String) async throws {
        // Mốc warm-up (khởi động / chọn trình đọc / tải xong): fp32 đã đủ mà file fp16/int8 cũ còn
        // sót (vd chép máy, tải bản mới ngoài app) thì dọn luôn, không chờ lượt tải kế tiếp.
        if ViPocketModelStore.isModelFileValid {
            ViPocketModelStore.removeLegacyModel()
        }
        // Nạp session là việc đồng bộ nặng và có caller thừa hưởng MainActor (nạp sẵn giọng dự
        // phòng) ⇒ đưa ra hàng đợi nền, không `Task.detached` (huỷ không truyền vào detached).
        // Huỷ giữa lúc nạp: chờ nạp xong (có giới hạn) rồi ném CancellationError ở chốt dưới.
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

    /// Nhả session + từ điển khi trình đọc rời ViPocket (và không làm giọng dự phòng).
    /// Không chặn main — xem `ViPocketEngine.release()`.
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
        let nativeSpeed = Self.clampedNativeSpeed(speed)
        let effectiveKey = synthesisKey ?? Self.makeDefaultSynthesisKey(
            text: text, speed: nativeSpeed, boundaryKind: boundaryKind
        )
        let payload = try await PiperSynthesisCoordinator.shared.enqueuePayload(
            priority: priority,
            requestID: requestID,
            synthesisKey: effectiveKey
        ) { [weak self] in
            guard let self else { throw CancellationError() }
            return try await self.executeInternalSynthesis(
                text: text, speed: nativeSpeed, boundaryKind: boundaryKind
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
        speed: Double,
        boundaryKind: TTSBoundaryKind
    ) async throws -> PiperSynthesisPayload {
        if PiperTTSService.isUnspeakable(text) { return Self.silencePayload(text: text) }
        guard isAvailable else {
            // Gọi đúng tên thứ thiếu: model đủ mà sea_g2p.bin thiếu / sai kích thước là lỗi bộ phiên âm.
            let failure: ViPocketEngine.Failure = ViPocketModelStore.isModelFileValid
                ? .dictionaryMissing : .modelMissing
            AppLogger.shared.log("❌ [ViPocket] Chưa tải đủ: \(failure.localizedDescription)")
            throw failure
        }
        let prepared = await OfflineTTSTextPipeline.prepare(text, profile: textProfile)
        try Task.checkCancellation()
        // Đoạn rỗng sau pipeline (chỉ sound-tag / URL / ký hiệu) ⇒ im lặng như Piper, không tổng
        // hợp dấu chấm mặc định của phonemizer.
        if PiperTTSService.isUnspeakable(prepared.text) { return Self.silencePayload(text: text) }

        let started = ProcessInfo.processInfo.systemUptime
        // Không `Task.detached`: detached không thừa hưởng huỷ của lượt tổng hợp nên bấm dừng /
        // tạm dừng vẫn chạy hết đoạn (nóng máy, chặn hàng đợi coordinator). Chạy thẳng trên task
        // của coordinator như vtts — `Task.checkCancellation()` giữa chunk trong engine cắt được.
        let output = try engine.synthesize(prepared: prepared, speed: speed)
        let sampleRate = ViPocketModelStore.sampleRate
        let pause = VieNeuTTSEngine.pauseSeconds(for: boundaryKind) / speed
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
            text: text, output: output, synthesisMs: synthesisMs,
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
        output: ViPocketEngine.Output,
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
            "voice=\(ViPocketModelStore.voiceID)",
            "chars=\(text.count)",
            "chunks=\(output.chunkCount)",
            String(format: "synthMs=%.0f", synthesisMs),
            String(format: "audio=%.2fs", speechSeconds),
            String(format: "speed=%.2f", speed),
            String(format: "pause=%.2fs", pause),
            "oov=\(output.spelledOOV)",
            "skip=\(output.skippedTokens)",
            "ignored=\(output.ignoredSymbols)",
            "dropped=\(output.droppedPhonemes)",
            "jp=\(japaneseEnabled ? "on" : "off")",
            "dict=\(dictionaryHits.map(String.init) ?? "off")",
            "RTF=\(rtf)",
            "boundary=\(boundaryKind.rawValue)",
            "thermal=\(ProcessInfo.processInfo.thermalState.rawValue)"
        ]
        AppLogger.shared.log("🗣️ [ViPocket] Đoạn: " + fields.joined(separator: " "))
    }

    private static func silencePayload(text: String) -> PiperSynthesisPayload {
        let spec = PiperTTSService.makeSilenceSpec(
            text: text, speed: 1.0, sampleRate: ViPocketModelStore.sampleRate
        )
        let data = WAVEncoder.encodePCM16(
            samples: spec.samples, sampleRate: spec.sampleRate, channels: 1
        )
        return PiperSynthesisPayload(
            data: data, pcmDuration: spec.pcmDuration, speechDuration: 0
        )
    }

    static func clampedNativeSpeed(_ speed: Double) -> Double {
        guard speed.isFinite, speed > 0 else { return 1 }
        return min(nativeSpeedRange.upperBound, max(nativeSpeedRange.lowerBound, speed))
    }

    /// Key mặc định khuôn `auto-<digest>`, tiền tố `vipocket` ⇒ không trùng khoá engine khác.
    private static func makeDefaultSynthesisKey(
        text: String,
        speed: Double,
        boundaryKind: TTSBoundaryKind
    ) -> String {
        let raw = "vipocket-fp32|\(ViPocketModelStore.voiceID)|\(String(format: "%.2f", speed))|\(boundaryKind.rawValue)|\(text)"
        var hash: UInt64 = 5381
        for byte in raw.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        return "auto-\(String(hash, radix: 16))"
    }
}
