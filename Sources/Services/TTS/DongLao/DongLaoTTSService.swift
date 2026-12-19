import Foundation

/// Trình đọc **DongLao-TTS v1 (Offline)** — `LocalTTSEngine` cho `tool == "donglao"`.
/// Model student GGUF q8_0, 40 giọng preset (mặc định `lan-anh`, tải lười từng giọng),
/// 24 kHz, phoneme IPA từ `sea_g2p.bin` dùng chung VieNeu.
///
/// Cùng hợp đồng NghiTTS / VieNeu / vtts / ViPocket: qua `PiperSynthesisCoordinator`
/// (4 mức ưu tiên, gộp theo `synthesisKey`, mỗi lúc một lượt), chữ qua
/// `OfflineTTSTextPipeline` profile `.dongLao` ở tầng service (giọng dự phòng nhận chữ
/// gốc), khoảng lặng đuôi theo `boundaryKind` (`VieNeuTTSEngine.pauseSeconds(for:)`),
/// WAV PCM16 mono, RTF ghi `TTSEngineRTFStore`.
///
/// **Tốc độ**: DongLao không có `length_scale` nên luôn tạo tiếng 1,0×; tốc độ nghe áp
/// ở trình phát (`TTSManager.localPlaybackRate` trả thẳng `speed` cho tool này — nhánh
/// mặc định, không cần sửa `TTSManager+LiveSpeed`). Vì vậy `speed` ở đây chỉ để log,
/// không vào khoá tổng hợp mặc định (cùng chữ + giọng ⇒ cùng WAV ở mọi tốc độ nghe) và
/// khoảng lặng đuôi không chia cho tốc độ (trình phát kéo cả đoạn lẫn lặng).
final class DongLaoTTSService: LocalTTSEngine, @unchecked Sendable {
    static let shared = DongLaoTTSService()

    static let tool = DongLaoModelStore.tool

    private let engine = DongLaoEngine()

    private init() {}

    var isAvailable: Bool { DongLaoModelStore.isInstalled && DongLaoEngine.isAvailable }

    var engineStatus: String {
        "DongLao-TTS v1 (GGUF q8_0, 40 giọng preset, 24 kHz, CPU 1 luồng)"
    }

    let textProfile: OfflineTTSTextProfile = .dongLao

    func prepare(voice: String) async throws {
        let voiceID = DongLaoVoiceCatalog.resolvedVoiceID(voice)
        try await DongLaoModelClient.downloadVoice(voiceID: voiceID)
        try await Task.detached(priority: .userInitiated) { [engine] in
            try engine.prepare(voiceID: voiceID)
        }.value
        // Chuẩn bị decoder Core ML ở nền (tải gói + biên dịch + tự kiểm) — không chặn
        // lượt đọc; chưa sẵn sàng thì đọc ggml như thường.
        Task { @MainActor in
            DongLaoCoreMLRoute.shared.prepareIfNeeded(reason: "engine DongLao khởi động")
        }
    }

    /// Nhả engine + từ điển khi trình đọc rời DongLao (và không làm giọng dự phòng).
    func releaseRuntime() {
        engine.release()
    }

    /// Chờ nhả engine xong rồi mới trả — đường xoá file model dùng bản này (khuôn ViPocket).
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
        let voiceID = DongLaoVoiceCatalog.resolvedVoiceID(voice)
        let effectiveKey = synthesisKey ?? Self.makeDefaultSynthesisKey(
            text: text, voiceID: voiceID, boundaryKind: boundaryKind
        )
        let payload = try await PiperSynthesisCoordinator.shared.enqueuePayload(
            priority: priority,
            requestID: requestID,
            synthesisKey: effectiveKey
        ) { [weak self] in
            guard let self else { throw CancellationError() }
            return try await self.executeInternalSynthesis(
                text: text, voiceID: voiceID, speed: speed, boundaryKind: boundaryKind
            )
        }
        return (
            data: payload.data,
            pcmDuration: payload.pcmDuration,
            queueWaitMs: payload.queueWaitMs,
            synthesisMs: payload.synthesisMs
        )
    }

    /// Cờ huỷ bắc cầu từ `Task` sang callback native chạy đồng bộ trong `dtts_stream`.
    private final class CancellationFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var cancelled = false
        func cancel() { lock.lock(); cancelled = true; lock.unlock() }
        var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return cancelled }
    }

    private func executeInternalSynthesis(
        text: String,
        voiceID: String,
        speed: Double,
        boundaryKind: TTSBoundaryKind
    ) async throws -> PiperSynthesisPayload {
        if PiperTTSService.isUnspeakable(text) { return Self.silencePayload(text: text) }
        guard DongLaoEngine.isAvailable else {
            AppLogger.shared.log("❌ [DongLao] Bản build thiếu DongLao.xcframework")
            throw DongLaoEngine.Failure.unavailable
        }
        guard DongLaoModelStore.isInstalled else {
            // Gọi đúng tên thứ thiếu / sai kích thước (khuôn ViPocket).
            let failure: DongLaoEngine.Failure = DongLaoModelStore.isModelFileValid
                ? .dictionaryMissing : .modelMissing
            AppLogger.shared.log("❌ [DongLao] Chưa tải đủ: \(failure.localizedDescription)")
            throw failure
        }
        // Giọng tải lười: chọn giọng mới / nghe thử mà chưa có file thì tải ngay tại đây.
        try await DongLaoModelClient.downloadVoice(voiceID: voiceID)
        // Lượt đọc qua giọng dự phòng có thể không qua `prepare` — vẫn kích chuẩn bị
        // Core ML ở nền (đã sẵn sàng / đã lỗi lượt này thì tự bỏ qua).
        Task { @MainActor in
            DongLaoCoreMLRoute.shared.prepareIfNeeded(reason: "đọc DongLao")
        }
        let prepared = await OfflineTTSTextPipeline.prepare(text, profile: textProfile)
        try Task.checkCancellation()
        // Đoạn rỗng sau pipeline (chỉ sound-tag / URL / ký hiệu) ⇒ im lặng như Piper / ViPocket,
        // không ném `emptyOutput` làm hỏng cả chương.
        if PiperTTSService.isUnspeakable(prepared.text) { return Self.silencePayload(text: text) }

        let flag = CancellationFlag()
        let started = ProcessInfo.processInfo.systemUptime
        let output = try await withTaskCancellationHandler {
            try await Task.detached(priority: .userInitiated) { [engine] in
                try engine.synthesize(
                    prepared: prepared, voiceID: voiceID,
                    shouldCancel: { flag.isCancelled }
                )
            }.value
        } onCancel: {
            flag.cancel()
        }
        let sampleRate = output.sampleRate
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
        VieNeuEngineBadgeStore.shared.recordDongLao(
            text: text, coreML: output.coreMLChunks > 0
        )
        Self.logChunk(
            text: text, voiceID: voiceID, output: output, synthesisMs: synthesisMs,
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
        voiceID: String,
        output: DongLaoEngine.Output,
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
            "voice=\(voiceID)",
            "chars=\(text.count)",
            "chunks=\(output.chunkCount)",
            String(format: "synthMs=%.0f", synthesisMs),
            String(format: "audio=%.2fs", speechSeconds),
            String(format: "speed=%.2f", speed),
            String(format: "pause=%.2fs", pause),
            "frames=\(output.frames)",
            "dropped=\(output.droppedPhonemes)",
            String(format: "nativeRTF=%.3f", output.nativeRTF),
            String(format: "firstAudioMs=%.0f", output.firstAudioMs),
            "route=\(output.coreMLChunks > 0 && output.ggmlChunks > 0 ? "mixed" : output.coreMLChunks > 0 ? "coreml" : "ggml")",
            String(format: "generate_ms=%.0f", output.generateMs),
            String(format: "decode_ms=%.0f", output.decodeMs),
            "jp=\(japaneseEnabled ? "on" : "off")",
            "dict=\(dictionaryHits.map(String.init) ?? "off")",
            "RTF=\(rtf)",
            "boundary=\(boundaryKind.rawValue)",
            "thermal=\(ProcessInfo.processInfo.thermalState.rawValue)"
        ]
        AppLogger.shared.log("🗣️ [DongLao] Đoạn: " + fields.joined(separator: " "))
    }

    private static func silencePayload(text: String) -> PiperSynthesisPayload {
        let spec = PiperTTSService.makeSilenceSpec(
            text: text, speed: 1.0, sampleRate: DongLaoModelStore.sampleRate
        )
        let data = WAVEncoder.encodePCM16(
            samples: spec.samples, sampleRate: spec.sampleRate, channels: 1
        )
        return PiperSynthesisPayload(
            data: data, pcmDuration: spec.pcmDuration, speechDuration: 0
        )
    }

    /// Key mặc định khuôn `auto-<digest>`, tiền tố `donglao-q8_0` (đổi từ `donglao-f16` ở 1.3.1383 để không phát lại tiếng đệm của bản f16) + giọng + route decoder
    /// (`coreml`/`ggml`, 1.3.1384 — tiếng hai route lệch mức f16, đệm không dùng lẫn khi đo A/B) ⇒ không trùng khoá engine khác / giọng khác / route khác.
    /// Không chứa tốc độ: WAV luôn 1,0× (xem doc type).
    private static func makeDefaultSynthesisKey(
        text: String,
        voiceID: String,
        boundaryKind: TTSBoundaryKind
    ) -> String {
        let raw = "donglao-q8_0|\(voiceID)|\(DongLaoCoreMLRoute.synthesisKeyComponent)"
            + "|\(boundaryKind.rawValue)|\(text)"
        var hash: UInt64 = 5381
        for byte in raw.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        return "auto-\(String(hash, radix: 16))"
    }
}
