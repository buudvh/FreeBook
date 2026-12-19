import AVFoundation
import CryptoKit
import Foundation
import OnnxRuntimeBindings

/// Encoder clone giọng **DongLao**: mẫu thu âm / file → embedding prompt `[frames, 64]`
/// bằng ONNX `encoder.onnx` chạy ORT trong app (runtime C++ `dtts_*` không có đường
/// encode mẫu; upstream cũng dùng encoder ONNX riêng cho GGUF — `VoiceEncoder`).
///
/// Gói encoder ~312 MiB (`encoder.onnx` + `encoder.weights` + `config.json`) tải riêng
/// khi người dùng clone lần đầu, **không** đóng gói IPA, kiểm kích thước + SHA-256 từng
/// file. Nguồn: `tts/donglao/encoder/` của kho dữ liệu app ghim
/// `DongLaoModelStore.dataRevision`; `encoder.weights` trên kho cắt 8 phần
/// `encoder.weights.part-00…07`, tải từng phần (kiểm SHA từng phần, phần đúng giữ lại
/// dùng tiếp khi tải dở) rồi ghép và kiểm SHA toàn file. Kiểm chứng trên VM 2026-12-19: encoder chạy
/// thật, mẫu 2,72 s → 34 frame × 64, ~3,9 s ở 2 luồng; SHA-256 file local khớp LFS
/// của kho gốc tại revision ghim.
///
/// Mẫu: giải mã mọi định dạng AVFoundation đọc được → mono 24 kHz float32 →
/// `DongLaoPromptTrim` chọn đoạn 5 s nhiều tiếng nhất + chuẩn hoá RMS −23 dBFS → `wave [1, 1, N]` →
/// `voice_latents [1, frames, 64]`. Session nạp một lượt rồi nhả ngay (312 MiB),
/// 2 luồng intra-op tắt spinning (lượt một lần, không phải đường đọc truyện).
enum DongLaoVoiceEncoder {
    enum Failure: LocalizedError {
        case badURL(String)
        case checksumMismatch(String)
        case encoderMissing
        case sampleTooShort
        case sampleUnreadable(String)
        case emptyOutput

        var errorDescription: String? {
            switch self {
            case .badURL(let what):
                return "Địa chỉ tải \(what) không hợp lệ."
            case .checksumMismatch(let name):
                return "File \(name) tải về không khớp SHA-256 đã ghim — đã xoá, hãy tải lại."
            case .encoderMissing:
                return "Chưa tải gói encoder clone giọng DongLao."
            case .sampleTooShort:
                return "Mẫu giọng quá ngắn — thu / chọn mẫu ít nhất 1 giây tiếng nói rõ."
            case .sampleUnreadable(let detail):
                return "Không đọc được file mẫu giọng: \(detail)"
            case .emptyOutput:
                return "Encoder không trả về embedding giọng."
            }
        }
    }

    struct PackFile: Sendable {
        let name: String
        let byteCount: Int64
        let sha256: String
    }

    /// File nhỏ tải thẳng; `encoder.weights` tải theo `weightsParts` rồi ghép.
    static let packFiles: [PackFile] = [
        PackFile(name: "config.json", byteCount: 1_561,
                 sha256: "e59b33f01c697b71a5baf5ab2c8a411ed58e4e97a6fa5b6acba7baa3e2853b99"),
        PackFile(name: "encoder.onnx", byteCount: 186_412,
                 sha256: "35176b7a85e1fa36b5ddb7d224106b8915da23043c49222c9acbfad6ba03d53b")
    ]
    static let weightsFile = PackFile(
        name: "encoder.weights", byteCount: 326_627_328,
        sha256: "2b287617d0f279c85c37e0669423bb508cf8609aee426bb9880bc49d95170afa"
    )
    /// 8 phần của `encoder.weights` trên kho (phần 00–06: 40 MiB, phần 07: phần còn lại).
    static let weightsParts: [PackFile] = [
        PackFile(name: "encoder.weights.part-00", byteCount: 41_943_040,
                 sha256: "a8552bf5482af9feee7a4cf8f23e7e85b455c8bc39543e8e56bb8dd3a13ae357"),
        PackFile(name: "encoder.weights.part-01", byteCount: 41_943_040,
                 sha256: "d54ea024d3c846fb892db6b1d99548ecc6f36fb71e9fe87628303f5dc87255c6"),
        PackFile(name: "encoder.weights.part-02", byteCount: 41_943_040,
                 sha256: "36ba37d934b2a45775be7e4f05114e0aaec122283ad88b32432508422b2fd110"),
        PackFile(name: "encoder.weights.part-03", byteCount: 41_943_040,
                 sha256: "c5b9c2e7098689b3fd062c19a37ec2190f6a1bbbe3ba3a425076c9eaeb43b501"),
        PackFile(name: "encoder.weights.part-04", byteCount: 41_943_040,
                 sha256: "18a9886efc79b52099155d9cbfebe66f546f0259cad67e38534eaed28450f447"),
        PackFile(name: "encoder.weights.part-05", byteCount: 41_943_040,
                 sha256: "a82d663512ea3efc387830d0b9078a602297f73d94bfc2df3a4091bf2cc209d1"),
        PackFile(name: "encoder.weights.part-06", byteCount: 41_943_040,
                 sha256: "15c7d827175969f3739f27fc0f8d4d9ccf3030b51ec3161e0a3fd92440bddb39"),
        PackFile(name: "encoder.weights.part-07", byteCount: 33_026_048,
                 sha256: "95e850c817cff87b8adc32eea6332a95e6382c9e81aba862c1e3606596ae3116")
    ]
    static var packByteCount: Int64 {
        packFiles.reduce(0) { $0 + $1.byteCount } + weightsFile.byteCount
    }

    static func directoryURL() throws -> URL {
        let directory = try DongLaoModelStore.directoryURL()
            .appendingPathComponent("Encoder", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private static func fileURL(_ name: String) throws -> URL {
        try directoryURL().appendingPathComponent(name)
    }

    private static func isFileValid(_ file: PackFile) -> Bool {
        guard let url = try? fileURL(file.name) else { return false }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? -1
        return Int64(size) == file.byteCount
    }

    /// Gói encoder đủ file đúng kích thước chưa (SHA kiểm lúc tải xong).
    static var isInstalled: Bool { packFiles.allSatisfy(isFileValid) && isFileValid(weightsFile) }

    /// Dung lượng còn thiếu của gói encoder — nhãn "Cần tải" ở sheet clone.
    static var missingByteCount: Int64 {
        let small = packFiles.filter { !isFileValid($0) }.reduce(0) { $0 + $1.byteCount }
        guard !isFileValid(weightsFile) else { return small }
        // Phần đã tải đúng kích thước giữ lại dùng tiếp khi ghép.
        return small + weightsParts.filter { !isFileValid($0) }.reduce(0) { $0 + $1.byteCount }
    }

    /// Tải phần còn thiếu của gói encoder, kiểm SHA-256 từng file/phần mới tải;
    /// đủ 8 phần thì ghép `encoder.weights` và kiểm SHA toàn file.
    static func downloadPack(report: @escaping @Sendable (Int64, Int64) -> Void) async throws {
        let missingSmall = packFiles.filter { !isFileValid($0) }
        let needsWeights = !isFileValid(weightsFile)
        let missingParts = needsWeights ? weightsParts.filter { !isFileValid($0) } : []
        let total = missingSmall.reduce(0) { $0 + $1.byteCount }
            + missingParts.reduce(0) { $0 + $1.byteCount }
        var completed: Int64 = 0
        report(0, total)
        for file in missingSmall + missingParts {
            try Task.checkCancellation()
            guard let url = AppDataRepository.url(
                path: "tts/donglao/encoder/\(file.name)",
                revision: DongLaoModelStore.dataRevision
            ) else { throw Failure.badURL("encoder DongLao \(file.name)") }
            let destination = try fileURL(file.name)
            let base = completed
            try await VieNeuTurboModelClient.transfer(
                session: .shared, from: url, to: destination,
                name: file.name, expectedBytes: file.byteCount
            ) { done, _ in report(base + done, total) }
            try verifyChecksum(of: destination, file: file)
            completed += file.byteCount
            report(completed, total)
        }
        if needsWeights {
            try assembleWeights()
        }
        AppLogger.shared.log("⬇️ [DongLao] Gói encoder clone đủ (\(packByteCount) byte)")
    }

    /// Ghép 8 phần thành `encoder.weights` (ghi file tạm rồi đổi tên), kiểm SHA toàn
    /// file; ghép xong xoá các phần. Lỗi giữa chừng giữ phần để tải/ghép lại.
    private static func assembleWeights() throws {
        let destination = try fileURL(weightsFile.name)
        let temporary = destination.appendingPathExtension("assembling")
        try? FileManager.default.removeItem(at: temporary)
        FileManager.default.createFile(atPath: temporary.path, contents: nil)
        let output = try FileHandle(forWritingTo: temporary)
        do {
            for part in weightsParts {
                let input = try FileHandle(forReadingFrom: fileURL(part.name))
                while let chunk = try input.read(upToCount: 1 << 20), !chunk.isEmpty {
                    try output.write(contentsOf: chunk)
                }
                try input.close()
            }
            try output.close()
        } catch {
            try? output.close()
            try? FileManager.default.removeItem(at: temporary)
            throw error
        }
        try verifyChecksum(of: temporary, file: weightsFile)
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.moveItem(at: temporary, to: destination)
        for part in weightsParts {
            try? FileManager.default.removeItem(at: fileURL(part.name))
        }
        AppLogger.shared.log("🧩 [DongLao] Đã ghép encoder.weights từ 8 phần, SHA-256 khớp")
    }

    /// Xoá gói encoder (~312 MiB) — giọng clone đã tạo vẫn dùng được, chỉ clone mới cần tải lại.
    static func deletePack() throws {
        let directory = try directoryURL()
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
        AppLogger.shared.log("🧹 [DongLao] Đã xoá gói encoder clone giọng")
    }

    struct EncodedSample: Sendable {
        let embedding: DongLaoVoiceCatalog.Embedding
        /// Giây mẫu gốc / giây giữ lại sau cắt — UI báo "đã cắt".
        let originalSeconds: Double
        let keptSeconds: Double
        let wasTrimmed: Bool
        /// Cảnh báo mẫu kém (quá nhỏ / ít tiếng) — UI hiện kèm toast đã tạo giọng.
        let warning: String?
    }

    /// Mẫu file → embedding. Chạy ngoài main (giải mã + ORT đồng bộ).
    static func encode(sampleURL: URL) throws -> EncodedSample {
        guard isInstalled else { throw Failure.encoderMissing }
        let wave = try decodeMono24k(sampleURL)
        let originalSeconds = Double(wave.count) / Double(DongLaoModelStore.sampleRate)
        let trimmed = DongLaoPromptTrim.trim(wave)
        guard trimmed.seconds >= 1.0, trimmed.samples.count >= 1920,
              trimmed.speechSeconds >= 0.5 else {
            throw Failure.sampleTooShort
        }
        let started = ProcessInfo.processInfo.systemUptime
        let embedding = try runEncoder(samples: trimmed.samples)
        let ms = (ProcessInfo.processInfo.systemUptime - started) * 1_000
        AppLogger.shared.log(String(
            format: "🗣️ [DongLao] Encode clone: mẫu %.2fs giữ %.2fs tiếng thật %.2fs "
                + "RMS %.1fdB đỉnh %.2f gain %+.1fdB frames=%d %.0fms",
            originalSeconds, trimmed.seconds, trimmed.speechSeconds,
            trimmed.speechRMSDB, trimmed.peak, trimmed.gainDB, embedding.frames, ms
        ))
        return EncodedSample(
            embedding: embedding,
            originalSeconds: originalSeconds,
            keptSeconds: trimmed.seconds,
            wasTrimmed: trimmed.wasTrimmed,
            warning: trimmed.warning
        )
    }

    // MARK: - ORT

    private static func runEncoder(samples: [Float]) throws -> DongLaoVoiceCatalog.Embedding {
        let env = try ORTEnv(loggingLevel: .warning)
        let options = try ORTSessionOptions()
        try options.setIntraOpNumThreads(2)
        try options.setGraphOptimizationLevel(.all)
        try options.addConfigEntry(withKey: "session.intra_op.allow_spinning", value: "0")
        // `encoder.weights` là external data nằm cạnh `encoder.onnx` — ORT tự nạp theo
        // đường dẫn tương đối trong graph, như decoder Core ML package.
        let session = try ORTSession(
            env: env, modelPath: try fileURL("encoder.onnx").path, sessionOptions: options
        )
        let inputData = samples.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        let inputBuffer = NSMutableData(data: inputData)
        let input = try ORTValue(
            tensorData: inputBuffer, elementType: .float,
            shape: [1, 1, NSNumber(value: samples.count)]
        )
        let outputs = try session.run(
            withInputs: ["wave": input], outputNames: ["voice_latents"], runOptions: nil
        )
        _ = inputBuffer
        guard let value = outputs["voice_latents"] else { throw Failure.emptyOutput }
        let data = try value.tensorData() as Data
        let count = data.count / MemoryLayout<Float>.size
        guard count > 0, count % DongLaoModelStore.voiceDim == 0 else {
            throw Failure.emptyOutput
        }
        var latents = [Float](repeating: 0, count: count)
        _ = latents.withUnsafeMutableBytes { data.copyBytes(to: $0) }
        guard latents.allSatisfy({ $0.isFinite }) else { throw Failure.emptyOutput }
        return DongLaoVoiceCatalog.Embedding(
            frames: count / DongLaoModelStore.voiceDim, samples: latents
        )
    }

    // MARK: - Giải mã mẫu

    /// File âm thanh bất kỳ AVFoundation đọc được → mono float32 24 kHz.
    private static func decodeMono24k(_ url: URL) throws -> [Float] {
        let file: AVAudioFile
        do {
            file = try AVAudioFile(forReading: url)
        } catch {
            throw Failure.sampleUnreadable(error.localizedDescription)
        }
        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: Double(DongLaoModelStore.sampleRate),
            channels: 1, interleaved: false
        ), let converter = AVAudioConverter(from: file.processingFormat, to: targetFormat) else {
            throw Failure.sampleUnreadable("không dựng được bộ chuyển đổi 24 kHz")
        }
        let inputFrames = AVAudioFrameCount(file.length)
        guard inputFrames > 0,
              let inputBuffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: inputFrames)
        else { throw Failure.sampleTooShort }
        do {
            try file.read(into: inputBuffer)
        } catch {
            throw Failure.sampleUnreadable(error.localizedDescription)
        }
        let ratio = targetFormat.sampleRate / file.processingFormat.sampleRate
        let outputCapacity = AVAudioFrameCount(Double(inputFrames) * ratio) + 4096
        guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outputCapacity)
        else { throw Failure.sampleUnreadable("không cấp được bộ đệm 24 kHz") }
        var supplied = false
        var conversionError: NSError?
        let status = converter.convert(to: outputBuffer, error: &conversionError) { _, outStatus in
            if supplied {
                outStatus.pointee = .endOfStream
                return nil
            }
            supplied = true
            outStatus.pointee = .haveData
            return inputBuffer
        }
        guard status != .error, let channel = outputBuffer.floatChannelData?[0] else {
            throw Failure.sampleUnreadable(conversionError?.localizedDescription ?? "chuyển đổi lỗi")
        }
        return Array(UnsafeBufferPointer(start: channel, count: Int(outputBuffer.frameLength)))
    }

    private static func verifyChecksum(of url: URL, file: PackFile) throws {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        guard digest == file.sha256 else {
            try? FileManager.default.removeItem(at: url)
            AppLogger.shared.log("❌ [DongLao] SHA-256 \(file.name) lệch: \(digest)")
            throw Failure.checksumMismatch(file.name)
        }
    }
}
