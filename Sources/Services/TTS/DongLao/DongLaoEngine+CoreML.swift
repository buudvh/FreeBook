import Foundation
#if canImport(DongLao)
import DongLao
#endif

/// Đường decoder Core ML của `DongLaoEngine` (1.3.1384): sinh latent bằng ggml
/// (`dtts_generate_latents`) rồi giải mã bằng `DongLaoCoreMLDecoder`; lỗi thì lui
/// `dtts_stream` ggml cùng seed. Tách file để `DongLaoEngine.swift` dưới trần 400 dòng.
#if canImport(DongLao)
extension DongLaoEngine {
    /// Một chunk chữ: route Core ML sẵn sàng thì sinh latent rồi decode Core ML; lỗi
    /// decode (không phải huỷ) ⇒ ghi lỗi cho route rồi chạy lại chunk bằng ggml cùng seed.
    static func synthesizeChunk(
        handle: OpaquePointer,
        ids: [Int32],
        voice: DongLaoVoiceCatalog.Embedding,
        shouldCancel: @escaping @Sendable () -> Bool
    ) throws -> StreamResult {
        if let decoder = DongLaoCoreMLRoute.decoderForSynthesis() {
            do {
                return try coreML(
                    handle: handle, ids: ids, voice: voice,
                    decoder: decoder, shouldCancel: shouldCancel
                )
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                DongLaoCoreMLRoute.recordFailure(reason: error.localizedDescription)
            }
        }
        return try stream(
            handle: handle, ids: ids, voice: voice, shouldCancel: shouldCancel
        )
    }

    /// Đường Core ML: `dtts_generate_latents` (LM + flow head ggml, 1 luồng poll=0 như
    /// cũ) → `DongLaoCoreMLDecoder` giải mã f=8 state carry + fade khớp engine.cpp.
    static func coreML(
        handle: OpaquePointer,
        ids: [Int32],
        voice: DongLaoVoiceCatalog.Embedding,
        decoder: DongLaoCoreMLDecoder,
        shouldCancel: @escaping @Sendable () -> Bool
    ) throws -> StreamResult {
        guard Int(dtts_latent_dim(handle)) == DongLaoCoreMLDecoder.latentDim else {
            throw Failure.native(
                "dtts_latent_dim",
                "chờ \(DongLaoCoreMLDecoder.latentDim), engine báo \(dtts_latent_dim(handle))"
            )
        }
        var params = synthParams()
        var stats = dtts_stats()
        var latentsPointer: UnsafeMutablePointer<Float>?
        var frames: Int32 = 0
        let status = ids.withUnsafeBufferPointer { idBuffer in
            voice.samples.withUnsafeBufferPointer { voiceBuffer in
                dtts_generate_latents(
                    handle, idBuffer.baseAddress, Int32(ids.count),
                    voiceBuffer.baseAddress, Int32(voice.frames),
                    &params, &latentsPointer, &frames, &stats
                )
            }
        }
        guard status == 0, let latentsPointer, frames >= 0 else {
            if let latentsPointer { dtts_free_latents(latentsPointer) }
            throw Failure.native("dtts_generate_latents", lastError(handle))
        }
        defer { dtts_free_latents(latentsPointer) }
        if shouldCancel() { throw CancellationError() }
        let frameCount = Int(frames)
        let latents = Array(UnsafeBufferPointer(
            start: latentsPointer, count: frameCount * DongLaoCoreMLDecoder.latentDim
        ))
        let decodeStarted = ProcessInfo.processInfo.systemUptime
        let samples = try decoder.decode(
            latents: latents, frames: frameCount, shouldCancel: shouldCancel
        )
        let decodeMs = (ProcessInfo.processInfo.systemUptime - decodeStarted) * 1_000
        let generateMs = stats.generate_ms
        let totalMs = generateMs + decodeMs
        return StreamResult(
            samples: samples, frames: frameCount, totalMs: totalMs,
            audioSeconds: Double(frameCount * DongLaoCoreMLDecoder.samplesPerFrame)
                / Double(DongLaoCoreMLDecoder.sampleRate),
            firstAudioMs: totalMs, isCoreML: true,
            generateMs: generateMs, decodeMs: decodeMs, prefillMs: stats.prefill_ms
        )
    }

    /// Log từng chunk chữ để so A/B hai route trên cùng máy (route, generate/decode, RTF).
    static func logChunkRoute(_ result: StreamResult) {
        let rtf = result.audioSeconds > 0.001
            ? result.totalMs / 1_000 / result.audioSeconds : 0
        AppLogger.shared.log(String(
            format: "🗣️ [DongLao] Chunk route=%@ frames=%ld prefill_ms=%.0f generate_ms=%.0f decode_ms=%.0f "
                + "total_ms=%.0f audio=%.2fs RTF=%.3f thermal=%ld",
            result.isCoreML ? "coreml" : "ggml", result.frames,
            result.prefillMs, result.generateMs, result.decodeMs, result.totalMs,
            result.audioSeconds, rtf, ProcessInfo.processInfo.thermalState.rawValue
        ))
    }
}
#endif
