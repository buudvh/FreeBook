import Foundation

/// Decoder DongLao qua **ORT Core ML EP (CPUOnly)** — thay decoder ggml trong `dtts_stream`
/// khi route Core ML sẵn sàng (`DongLaoCoreMLRoute`). LM + flow head vẫn ggml
/// (`dtts_generate_latents`, patch latent API); file này chỉ giải mã latent → wave.
///
/// Graph tĩnh f=8 (640 ms/chunk): latent `[frames, 64]` float32 row-major đã chuẩn hoá,
/// 1 khung = 1920 mẫu @ 24 kHz, 18 state causal mang qua chunk trong cùng utterance
/// (tổng 65.136 float, khởi tạo 0), khung lẻ cuối đệm latent 0 rồi cắt wave (nhân quả ⇒
/// phần thật không đổi). Fade không nằm trong graph: tự fade-in 20 ms + fade-out 40 ms
/// đúng công thức engine.cpp để tiếng khớp đường ggml (đo trên VM: latent cùng seed →
/// wave ONNX so wave ggml SNR 72,4 dB, lệch do decoder ggml f16).
///
/// Session theo đúng mẫu VieNeu (`VieNeuCoreMLFlowBackend`): `MLProgram` + `CPUOnly` +
/// `RequireStaticInputShapes=1` + `ModelCacheDirectory`, threads=2, trọng số external nạp
/// từ bộ nhớ qua `VieNeuONNXProbeSession.WeightFile` (né lỗi external-data ORT 1.24.2).
/// Không an toàn đa luồng — chỉ gọi trong khoá tổng hợp của `DongLaoEngine` (chuẩn bị /
/// tự kiểm chạy ngoài lượt đọc, không chồng lượt tổng hợp nào vì coordinator một lượt).
final class DongLaoCoreMLDecoder: @unchecked Sendable {
    static let framesPerChunk = 8
    static let latentDim = 64
    static let samplesPerFrame = 1920
    static let sampleRate = 24_000
    /// Ngưỡng tự kiểm golden: SNR wave Core ML so wave tham chiếu graph động phải ≥ 90 dB
    /// (spike đo ~119 dB trên ORT CPU; thấp hơn ngưỡng là graph/bản biên dịch có vấn đề).
    static let goldenSNRThresholdDB = 90.0
    /// (channels, length) của `state_0...state_17`, tất cả float32 `[1, C, L]`.
    static let stateShapes: [(Int, Int)] = [
        (64, 6), (384, 16), (384, 6), (384, 18), (384, 54),
        (192, 8), (192, 6), (192, 18), (192, 54),
        (96, 5), (96, 6), (96, 18), (96, 54),
        (48, 3), (48, 6), (48, 18), (48, 54), (48, 6),
    ]

    enum Failure: LocalizedError {
        case failure(String)
        var errorDescription: String? {
            switch self { case .failure(let message): return message }
        }
    }

    private var session: VieNeuONNXProbeSession?

    var isPrepared: Bool { session != nil }

    /// Dựng session = biên dịch Core ML lần đầu (có thể vài chục giây, A13 có thể chết
    /// app) hoặc nạp bản đã biên dịch trong cache (~0,2 s). Chỉ gọi ở bước chuẩn bị nền
    /// của `DongLaoCoreMLRoute` (app đang mở, marker `compiling-<revision>` đã ghi khi
    /// phải biên dịch thật), **không** ở lượt đọc đầu. `logPath` bắt stderr ORT (bảng
    /// partition) để chẩn đoán.
    func prepare(package: DongLaoCoreMLPackage) throws {
        try FileManager.default.createDirectory(
            at: package.cacheDirectory, withIntermediateDirectories: true
        )
        try FileManager.default.createDirectory(
            at: package.rootURL, withIntermediateDirectories: true
        )
        try package.writeKeyedGraphIfNeeded()
        session = try VieNeuONNXProbeSession(
            modelPath: package.keyedGraphURL.path,
            provider: "CoreML",
            options: [
                "ModelFormat": "MLProgram",
                "MLComputeUnits": "CPUOnly",
                "RequireStaticInputShapes": "1",
                "ModelCacheDirectory": package.cacheDirectory.path,
            ],
            threads: 2,
            logPath: package.partitionLogURL.path,
            weights: [.init(
                name: "decoder.weights",
                path: package.url("decoder.weights").path
            )]
        )
    }

    func release() { session = nil }

    /// Giải mã toàn bộ latent của một utterance. Lỗi bất kỳ ⇒ throw, caller chạy lại chunk
    /// bằng đường ggml `dtts_stream` (cùng seed ⇒ cùng latent, chỉ tốn thêm thời gian LM).
    /// `frames < 2` ⇒ rỗng (engine.cpp không phát tiếng). `applyFades = false` chỉ cho
    /// tự kiểm golden (wave tham chiếu chưa fade).
    func decode(
        latents: [Float],
        frames: Int,
        applyFades: Bool = true,
        shouldCancel: @escaping @Sendable () -> Bool = { false }
    ) throws -> [Float] {
        guard let session else { throw Failure.failure("session Core ML chưa dựng") }
        guard frames >= 2 else { return [] }
        guard latents.count >= frames * Self.latentDim else {
            throw Failure.failure(
                "latent thiếu: \(latents.count) float cho \(frames) khung"
            )
        }
        let chunkFrames = Self.framesPerChunk
        var states: [String: VieNeuONNXProbeSession.Tensor] = [:]
        for (index, shape) in Self.stateShapes.enumerated() {
            states["state_\(index)"] = .init(
                values: [Float](repeating: 0, count: shape.0 * shape.1),
                shape: [1, Int64(shape.0), Int64(shape.1)]
            )
        }
        var wave: [Float] = []
        wave.reserveCapacity(frames * Self.samplesPerFrame)
        var start = 0
        while start < frames {
            if shouldCancel() { throw CancellationError() }
            let take = min(chunkFrames, frames - start)
            var chunk = [Float](repeating: 0, count: chunkFrames * Self.latentDim)
            chunk.replaceSubrange(
                0..<(take * Self.latentDim),
                with: latents[(start * Self.latentDim)..<((start + take) * Self.latentDim)]
            )
            var feeds = states
            feeds["latents"] = .init(
                values: chunk, shape: [1, Int64(chunkFrames), Int64(Self.latentDim)]
            )
            let outputs = try session.run(feeds)
            guard let piece = outputs["wave"]?.values,
                  piece.count >= take * Self.samplesPerFrame else {
                throw Failure.failure("decoder không trả đủ wave")
            }
            wave.append(contentsOf: piece.prefix(take * Self.samplesPerFrame))
            for index in Self.stateShapes.indices {
                guard let next = outputs["new_state_\(index)"] else {
                    throw Failure.failure("decoder thiếu new_state_\(index)")
                }
                states["state_\(index)"] = next
            }
            start += take
        }
        if applyFades { Self.applyFades(&wave) }
        return wave
    }

    /// Fade y hệt engine.cpp: fade-in 20 ms đầu, fade-out 40 ms cuối (hold-back tail).
    static func applyFades(_ wave: inout [Float]) {
        let fadeIn = min(sampleRate * 20 / 1000, wave.count)
        if fadeIn > 1 {
            for i in 0..<fadeIn {
                wave[i] *= 0.5 - 0.5 * cos(Float.pi * Float(i) / Float(fadeIn))
            }
        }
        let hold = min(sampleRate * 40 / 1000, wave.count)
        if hold > 1 {
            let base = wave.count - hold
            for i in 0..<hold {
                wave[base + i] *= 0.5 * (1 + cos(Float.pi * Float(i) / Float(hold - 1)))
            }
        }
    }

    // MARK: - Tự kiểm golden

    /// Chạy `golden.bin` (magic `DLG1`, u32 frames, u32 samples, latent f32, wave f32
    /// little-endian — 16 khung latent cố định + wave graph động chưa fade) qua decoder
    /// này, trả SNR dB. Caller so với `goldenSNRThresholdDB`.
    func goldenSNRdB(package: DongLaoCoreMLPackage) throws -> Double {
        let data = try Data(contentsOf: package.url("golden.bin"))
        let headerBytes = 12
        guard data.count > headerBytes,
              String(decoding: data.prefix(4), as: UTF8.self) == "DLG1" else {
            throw Failure.failure("golden.bin sai magic DLG1")
        }
        let frames = Int(Self.readUInt32LE(data, offset: 4))
        let samples = Int(Self.readUInt32LE(data, offset: 8))
        let latentCount = frames * Self.latentDim
        guard frames >= 2, samples == frames * Self.samplesPerFrame,
              data.count == headerBytes + (latentCount + samples) * 4 else {
            throw Failure.failure(
                "golden.bin sai kích thước: frames=\(frames) samples=\(samples) byte=\(data.count)"
            )
        }
        let latents = Self.readFloatsLE(data, offset: headerBytes, count: latentCount)
        let reference = Self.readFloatsLE(
            data, offset: headerBytes + latentCount * 4, count: samples
        )
        let wave = try decode(latents: latents, frames: frames, applyFades: false)
        guard wave.count == samples else {
            throw Failure.failure("golden wave \(wave.count) mẫu, chờ \(samples)")
        }
        var signal = 0.0
        var noise = 0.0
        for index in 0..<samples {
            let ref = Double(reference[index])
            let diff = Double(wave[index]) - ref
            signal += ref * ref
            noise += diff * diff
        }
        guard signal > 0 else { throw Failure.failure("golden wave tham chiếu rỗng") }
        if noise == 0 { return 200 }
        return 10 * log10(signal / noise)
    }

    private static func readUInt32LE(_ data: Data, offset: Int) -> UInt32 {
        data.withUnsafeBytes { buffer in
            UInt32(littleEndian: buffer.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
        }
    }

    private static func readFloatsLE(_ data: Data, offset: Int, count: Int) -> [Float] {
        data.withUnsafeBytes { buffer in
            (0..<count).map { index in
                Float(bitPattern: UInt32(littleEndian: buffer.loadUnaligned(
                    fromByteOffset: offset + index * 4, as: UInt32.self
                )))
            }
        }
    }
}
