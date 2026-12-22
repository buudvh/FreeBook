import Foundation
import OnnxRuntimeBindings

/// Runtime ONNX của ViPocket-TTS v2 (Matcha-TTS + Vocos, fp16 44,7 MB, hai giọng): một
/// `ORTSession`, **1 luồng** intra-op, tắt spinning (`session.intra_op.allow_spinning=0`) —
/// cấu hình mát máy đã đo trên máy phát triển 2026-12-22: RTF 0,102/0,100 ở 1 luồng hai giọng,
/// đa luồng tốn CPU hơn mà không nhanh đáng kể.
///
/// Đầu vào: `input` int64 token `add_blank`, `input_lengths`, `sid` (0 Ngọc Huyền /
/// 1 Thiền Tâm Đức), `scales` `[noise 0.667, length mặc định giọng/tốc độ, noiseW 0.45]`
/// (khuyến nghị của tác giả). Đầu ra float 24 kHz, mức gốc RMS khoảng −18,3 dBFS đã gần mốc
/// chuẩn hoá −17,8 dBFS của bước phát chung nên không kéo gain cố định như v1, chỉ ghìm đỉnh 0,95.
final class ViPocketEngine: @unchecked Sendable {
    enum Failure: LocalizedError {
        case modelMissing
        case dictionaryMissing
        case emptyOutput

        var errorDescription: String? {
            switch self {
            case .modelMissing:
                return "Chưa tải model ViPocket — mở Cài đặt TTS › Giọng đọc để tải."
            case .dictionaryMissing:
                return "Chưa có bộ phiên âm sea_g2p.bin — tải model ViPocket để lấy kèm."
            case .emptyOutput:
                return "Model ViPocket không trả về tiếng."
            }
        }
    }

    private let lock = NSLock()
    private var env: ORTEnv?
    private var session: ORTSession?
    private var phonemizer: ViPocketPhonemizer?

    /// Nạp session + từ điển nếu chưa nạp. Idempotent, gọi được ngoài main.
    func prepare() throws {
        lock.lock()
        defer { lock.unlock() }
        if session != nil, phonemizer != nil { return }
        guard ViPocketModelStore.isInstalled else {
            // Gọi đúng tên thứ thiếu / sai kích thước: model chưa đủ ⇒ modelMissing (kể cả khi
            // sea_g2p.bin cũng thiếu); model đủ mà bộ phiên âm thiếu / sai kích thước ⇒ dictionaryMissing.
            throw ViPocketModelStore.isModelFileValid ? Failure.dictionaryMissing : Failure.modelMissing
        }
        let started = ProcessInfo.processInfo.systemUptime
        let env = try ORTEnv(loggingLevel: .warning)
        let options = try ORTSessionOptions()
        try options.setIntraOpNumThreads(1)
        try options.setGraphOptimizationLevel(.all)
        // Luồng pool ngủ khi rảnh thay vì quay rỗng đốt CPU (bài học spin của VieNeu).
        try options.addConfigEntry(
            withKey: "session.intra_op.allow_spinning", value: "0"
        )
        var provider = "cpu"
        do {
            let xnnpack = ORTXnnpackExecutionProviderOptions()
            xnnpack.intra_op_num_threads = 1
            try options.appendXnnpackExecutionProvider(with: xnnpack)
            provider = "xnnpack"
        } catch {
            AppLogger.shared.log("ℹ️ [ViPocket] XNNPACK không khả dụng, dùng CPU provider: \(error.localizedDescription)")
        }
        let modelURL = try ViPocketModelStore.modelURL()
        let session = try ORTSession(
            env: env, modelPath: modelURL.path, sessionOptions: options
        )
        let dictionary = try SeaG2P(binURL: ViPocketModelStore.g2pURL())
        self.env = env
        self.session = session
        self.phonemizer = ViPocketPhonemizer(dictionary: dictionary)
        let ms = (ProcessInfo.processInfo.systemUptime - started) * 1_000
        AppLogger.shared.log(String(
            format: "🗣️ [ViPocket] Nạp model provider=%@ threads=1 spinning=off %.0fms",
            provider, ms
        ))
    }

    /// Nhả session + từ điển (trình đọc rời ViPocket và không làm giọng dự phòng). **Không chặn
    /// người gọi**: lượt tổng hợp đang chạy giữ `lock` tới hết chunk, chờ nó trên main là đứng UI
    /// (khuôn `VttsRuntime.releaseAll`) ⇒ việc nhả xếp ngoài main, chờ lượt đó xong mới nhả.
    func release() {
        DispatchQueue.global(qos: .utility).async { [self] in releaseLocked() }
    }

    /// Như `release()` nhưng chờ nhả xong — đường xoá file model phải chờ, không xoá dưới chân
    /// session đang nạp / đang chạy.
    func releaseAndWait() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async { [self] in
                releaseLocked()
                continuation.resume()
            }
        }
    }

    private func releaseLocked() {
        lock.lock()
        defer { lock.unlock() }
        session = nil
        phonemizer = nil
        env = nil
    }

    struct Output {
        let samples: [Float]
        let chunkCount: Int
        let spelledOOV: Int
        let skippedTokens: Int
        let ignoredSymbols: Int
        let droppedPhonemes: Int
    }

    /// Tổng hợp một đoạn đã qua pipeline. Chạy đồng bộ trên luồng gọi (service đưa vào
    /// `PiperSynthesisCoordinator` + QoS userInitiated); huỷ kiểm giữa các chunk.
    func synthesize(
        prepared: OfflineTTSTextPipeline.Prepared,
        voice: ViPocketModelStore.Voice,
        speed: Double
    ) throws -> Output {
        try prepare()
        lock.lock()
        defer { lock.unlock() }
        guard let session, let phonemizer else { throw Failure.modelMissing }

        let phonemized = phonemizer.phonemize(prepared)
        var samples: [Float] = []
        for (index, chunk) in phonemized.chunks.enumerated() {
            try Task.checkCancellation()
            let chunkSamples = try run(session: session, tokens: chunk.tokens, voice: voice, speed: speed)
            if index > 0 {
                // Khoảng lặng ngắn giữa chunk (frontend không cho thông tin gap).
                samples.append(contentsOf: repeatElement(
                    Float(0), count: ViPocketModelStore.sampleRate * 12 / 100
                ))
            }
            samples.append(contentsOf: Self.trimSilence(chunkSamples))
        }
        guard !samples.isEmpty else { throw Failure.emptyOutput }
        Self.normalizeLevel(&samples)
        return Output(
            samples: samples,
            chunkCount: phonemized.chunks.count,
            spelledOOV: phonemized.spelledOOV,
            skippedTokens: phonemized.skippedTokens,
            ignoredSymbols: phonemized.ignoredSymbols,
            droppedPhonemes: phonemized.droppedPhonemes
        )
    }

    private func run(
        session: ORTSession, tokens: [Int64], voice: ViPocketModelStore.Voice, speed: Double
    ) throws -> [Float] {
        let inputData = tokens.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Int64>.size)
        }
        let inputBuffer = NSMutableData(data: inputData)
        let inputTensor = try ORTValue(
            tensorData: inputBuffer,
            elementType: .int64,
            shape: [1, NSNumber(value: tokens.count)]
        )
        var lengthValue = Int64(tokens.count)
        let lengthBuffer = NSMutableData(
            bytes: &lengthValue, length: MemoryLayout<Int64>.size
        )
        let lengthTensor = try ORTValue(
            tensorData: lengthBuffer, elementType: .int64, shape: [1]
        )
        var speakerValue = voice.speakerID
        let speakerBuffer = NSMutableData(
            bytes: &speakerValue, length: MemoryLayout<Int64>.size
        )
        let speakerTensor = try ORTValue(
            tensorData: speakerBuffer, elementType: .int64, shape: [1]
        )
        let clampedSpeed = min(2.0, max(0.5, speed.isFinite && speed > 0 ? speed : 1))
        // Length mặc định riêng từng giọng (Ngọc Huyền 1,00 / Thiền Tâm Đức 0,85) chia tốc độ nghe.
        let scales: [Float] = [0.667, Float(voice.defaultLengthScale / clampedSpeed), 0.45]
        let scalesData = scales.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        let scalesBuffer = NSMutableData(data: scalesData)
        let scalesTensor = try ORTValue(
            tensorData: scalesBuffer, elementType: .float, shape: [3]
        )

        let outputs = try session.run(
            withInputs: [
                "input": inputTensor,
                "input_lengths": lengthTensor,
                "sid": speakerTensor,
                "scales": scalesTensor
            ],
            outputNames: ["output"],
            runOptions: nil
        )
        _ = inputBuffer
        _ = lengthBuffer
        _ = speakerBuffer
        _ = scalesBuffer
        guard let value = outputs["output"] else { throw Failure.emptyOutput }
        let data = try value.tensorData() as Data
        let count = data.count / MemoryLayout<Float>.size
        var samples = [Float](repeating: 0, count: count)
        _ = samples.withUnsafeMutableBytes { data.copyBytes(to: $0) }
        return samples
    }

    /// Cắt lặng đầu / cuối chunk (ngưỡng thấp, giữ tối thiểu 50 ms) để nối chunk không hụt nhịp.
    private static func trimSilence(_ samples: [Float]) -> [Float] {
        let threshold: Float = 0.002
        guard let first = samples.firstIndex(where: { abs($0) > threshold }),
              let last = samples.lastIndex(where: { abs($0) > threshold }) else {
            return samples
        }
        let pad = ViPocketModelStore.sampleRate / 50
        let start = max(0, first - pad)
        let end = min(samples.count, last + pad + 1)
        return Array(samples[start..<end])
    }

    /// Mức gốc v2 RMS khoảng −18,3 dBFS, bước phát chung chuẩn hoá về −17,8 dBFS;
    /// ở đây chỉ ghìm đỉnh 0,95 (đỉnh mẫu Thiền Tâm Đức chạm 0,98–1,00).
    private static func normalizeLevel(_ samples: inout [Float]) {
        var peak: Float = 0
        for index in samples.indices {
            peak = max(peak, abs(samples[index]))
        }
        guard peak > 0.95 else { return }
        let scale = 0.95 / peak
        for index in samples.indices { samples[index] *= scale }
    }
}
