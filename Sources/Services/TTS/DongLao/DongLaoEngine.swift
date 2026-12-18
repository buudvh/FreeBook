import Foundation
#if canImport(DongLao)
import DongLao
#endif

/// Runtime native của **DongLao-TTS v1**: bọc C API `dtts_*` của module `DongLao`
/// (xcframework đóng gói riêng từ `donglao-tts/cpp`, header `dtts_c.h`).
///
/// ## Cấu hình mát máy (bắt buộc)
/// `lm_threads = 1`, `dec_threads = 1`, `poll = 0` (luồng pool ngủ giữa các op thay vì
/// quay rỗng đốt CPU — bài học spin của VieNeu/ViPocket), `use_mmap = 1` (trọng số nằm
/// trong file mmap, không nạp 77 MB vào RAM), `kv_f16 = 1` (KV cache nửa bộ nhớ).
/// Tham số sinh: `temp < 0` + `eos_threshold = NaN` = mặc định của model, seed cố định
/// (đọc lại cùng đoạn ra cùng tiếng, đệm tiếng không lệch), `overlap = 0` (callback chạy
/// trên chính luồng gọi — đơn giản và an toàn), `chunk_frames = 4`, `first_chunk = 1`,
/// trần 20 s/chunk (`max_sec`).
///
/// ## Một khoá cho mọi thứ
/// Engine native không an toàn đa luồng (một engine = một lượt đọc) và `SeaG2P` cũng vậy
/// (cache trần) ⇒ một `NSLock` bọc trọn phonemize + synthesize như ViPocket/VieNeu.
/// Huỷ giữa chừng: callback trả nonzero khi `shouldCancel` bật.
///
/// ## Bản build không có framework
/// Mọi chỗ chạm `DongLao` nằm trong `#if canImport(DongLao)`; nhánh còn lại ném
/// `Failure.unavailable` để app vẫn biên dịch được khi CI chưa dựng xcframework —
/// cùng khuôn `VieNeuTurboRuntime` với `AudioCpp`.
final class DongLaoEngine: @unchecked Sendable {
    enum Failure: LocalizedError {
        case unavailable
        case modelMissing
        case dictionaryMissing
        case voiceMissing(String)
        case emptyOutput
        case native(String, String)

        var errorDescription: String? {
            switch self {
            case .unavailable:
                return "Bản build này chưa có DongLao (thiếu DongLao.xcframework)."
            case .modelMissing:
                return "Chưa tải model DongLao — mở Cài đặt TTS › Giọng đọc để tải."
            case .dictionaryMissing:
                return "Chưa có bộ phiên âm sea_g2p.bin — tải model DongLao để lấy kèm."
            case .voiceMissing(let voiceID):
                return "Chưa tải giọng DongLao \"\(voiceID)\" — chọn lại giọng để tải."
            case .emptyOutput:
                return "Model DongLao không trả về tiếng."
            case .native(let function, let detail):
                return "\(function) lỗi: \(detail)"
            }
        }
    }

    /// Trần ký tự một chunk đưa vào model (khuyến nghị của DongLao; trần cứng 20 s/chunk).
    static let maxChunkCharacters = 180
    /// Seed cố định cho mọi lượt — cùng chữ + cùng giọng ⇒ cùng tiếng.
    static let seed: UInt64 = 42

    private let lock = NSLock()
    #if canImport(DongLao)
    private var handle: OpaquePointer?
    #endif
    private var dictionary: SeaG2P?
    private var voiceCache: [String: DongLaoVoiceCatalog.Embedding] = [:]
    /// Tần số mẫu engine báo lúc nạp (`dtts_sample_rate`); chưa nạp ⇒ hằng của kho.
    private(set) var sampleRate = DongLaoModelStore.sampleRate

    static var isAvailable: Bool {
        #if canImport(DongLao)
        return true
        #else
        return false
        #endif
    }

    deinit { release() }

    /// Nạp engine + từ điển + embedding giọng nếu chưa nạp. Idempotent, gọi ngoài main.
    /// Giọng chưa tải ⇒ `Failure.voiceMissing` (service tải lười trước khi gọi).
    func prepare(voiceID: String) throws {
        lock.lock()
        defer { lock.unlock() }
        try prepareLocked(voiceID: voiceID)
    }

    /// Nhả engine + từ điển + cache giọng (trình đọc rời DongLao, không làm giọng dự phòng).
    func release() {
        lock.lock()
        defer { lock.unlock() }
        #if canImport(DongLao)
        if let handle { dtts_free(handle) }
        handle = nil
        #endif
        dictionary = nil
        voiceCache.removeAll()
    }

    struct Output {
        let samples: [Float]
        let sampleRate: Int
        let chunkCount: Int
        /// Phoneme lạ bị `dtts_ids_from_phonemes` bỏ qua, cộng mọi chunk.
        let droppedPhonemes: Int
        /// Thống kê native cộng dồn (`dtts_stats`): RTF = tổng thời gian / giây tiếng.
        let frames: Int
        let nativeTotalMs: Double
        let nativeAudioSeconds: Double
        let firstAudioMs: Double
        var nativeRTF: Double {
            nativeAudioSeconds > 0.001 ? nativeTotalMs / 1_000 / nativeAudioSeconds : 0
        }
    }

    /// Tổng hợp một đoạn đã qua pipeline với giọng `voiceID`. Chạy đồng bộ trên luồng gọi
    /// (service đưa vào `PiperSynthesisCoordinator` + QoS userInitiated).
    func synthesize(
        prepared: OfflineTTSTextPipeline.Prepared,
        voiceID: String,
        shouldCancel: @escaping @Sendable () -> Bool = { Task.isCancelled }
    ) throws -> Output {
        lock.lock()
        defer { lock.unlock() }
        try prepareLocked(voiceID: voiceID)
        guard let dictionary, let voice = voiceCache[voiceID] else {
            throw Failure.voiceMissing(voiceID)
        }
        #if canImport(DongLao)
        guard let handle else { throw Failure.modelMissing }
        let chunks = Self.chunkText(prepared.text)
        var samples: [Float] = []
        var dropped = 0
        var frames = 0
        var totalMs = 0.0
        var audioSeconds = 0.0
        var firstAudioMs = 0.0
        for (index, chunk) in chunks.enumerated() {
            if shouldCancel() { throw CancellationError() }
            let phonemes = dictionary.phonemize(text: chunk)
            let (ids, chunkDropped) = try Self.phonemeIDs(handle: handle, phonemes: phonemes)
            dropped += chunkDropped
            guard !ids.isEmpty else { continue }
            let result = try Self.stream(
                handle: handle, ids: ids, voice: voice, shouldCancel: shouldCancel
            )
            if index > 0, !samples.isEmpty, !result.samples.isEmpty {
                // Lặng ngắn giữa chunk (model không cho thông tin gap).
                samples.append(contentsOf: repeatElement(Float(0), count: sampleRate / 10))
            }
            samples.append(contentsOf: Self.trimSilence(result.samples, sampleRate: sampleRate))
            frames += result.frames
            totalMs += result.totalMs
            audioSeconds += result.audioSeconds
            if firstAudioMs == 0 { firstAudioMs = result.firstAudioMs }
        }
        guard !samples.isEmpty else { throw Failure.emptyOutput }
        Self.clampPeak(&samples)
        return Output(
            samples: samples, sampleRate: sampleRate, chunkCount: chunks.count,
            droppedPhonemes: dropped, frames: frames, nativeTotalMs: totalMs,
            nativeAudioSeconds: audioSeconds, firstAudioMs: firstAudioMs
        )
        #else
        throw Failure.unavailable
        #endif
    }

    // MARK: - Nạp / nhả (đang giữ lock)

    private func prepareLocked(voiceID: String) throws {
        #if canImport(DongLao)
        if handle == nil {
            guard DongLaoModelStore.isInstalled else {
                let modelExists = (try? DongLaoModelStore.modelURL()).map {
                    FileManager.default.fileExists(atPath: $0.path)
                } ?? false
                throw modelExists ? Failure.dictionaryMissing : Failure.modelMissing
            }
            let started = ProcessInfo.processInfo.systemUptime
            var options = dtts_default_options()
            options.lm_threads = 1
            options.dec_threads = 1
            options.kv_f16 = 1
            options.poll = 0
            options.use_mmap = 1
            let modelURL = try DongLaoModelStore.modelURL()
            let created = modelURL.path.withCString { dtts_create($0, &options) }
            guard let created else {
                throw Failure.native("dtts_create", Self.lastError(nil))
            }
            handle = created
            let rate = Int(dtts_sample_rate(created))
            if rate > 0 { sampleRate = rate }
            let ms = (ProcessInfo.processInfo.systemUptime - started) * 1_000
            AppLogger.shared.log(String(
                format: "🗣️ [DongLao] Nạp model lm/dec threads=1 poll=0 mmap=1 kv_f16=1 sampleRate=%d %.0fms",
                sampleRate, ms
            ))
        }
        if dictionary == nil {
            dictionary = try SeaG2P(binURL: DongLaoModelStore.g2pURL())
        }
        if voiceCache[voiceID] == nil {
            guard let url = try? DongLaoModelStore.voiceURL(voiceID: voiceID),
                  let data = try? Data(contentsOf: url, options: .mappedIfSafe),
                  let embedding = DongLaoVoiceCatalog.parseVoiceEmbedding(data) else {
                throw Failure.voiceMissing(voiceID)
            }
            voiceCache[voiceID] = embedding
            AppLogger.shared.log("🗣️ [DongLao] Nạp giọng \(voiceID) frames=\(embedding.frames)")
        }
        #else
        throw Failure.unavailable
        #endif
    }

    #if canImport(DongLao)
    private static func lastError(_ handle: OpaquePointer?) -> String {
        guard let pointer = dtts_last_error(handle) else { return "không rõ" }
        return String(cString: pointer)
    }

    /// Chuỗi phoneme IPA → id; phoneme lạ bị bỏ và đếm vào `dropped`.
    private static func phonemeIDs(
        handle: OpaquePointer, phonemes: String
    ) throws -> (ids: [Int32], dropped: Int) {
        let capacity = phonemes.utf8.count + 16
        var ids = [Int32](repeating: 0, count: capacity)
        var dropped: Int32 = 0
        let count = phonemes.withCString { utf8 in
            ids.withUnsafeMutableBufferPointer { buffer in
                dtts_ids_from_phonemes(
                    handle, utf8, buffer.baseAddress, Int32(capacity), &dropped
                )
            }
        }
        guard count >= 0 else {
            throw Failure.native("dtts_ids_from_phonemes", lastError(handle))
        }
        return (Array(ids.prefix(Int(count))), Int(dropped))
    }

    /// Hộp gom mẫu cho callback C (không capture được trong `@convention(c)`).
    private final class StreamBox {
        var samples: [Float] = []
        var cancelled = false
        let shouldCancel: @Sendable () -> Bool
        init(shouldCancel: @escaping @Sendable () -> Bool) { self.shouldCancel = shouldCancel }
    }

    private struct StreamResult {
        let samples: [Float]
        let frames: Int
        let totalMs: Double
        let audioSeconds: Double
        let firstAudioMs: Double
    }

    private static func stream(
        handle: OpaquePointer,
        ids: [Int32],
        voice: DongLaoVoiceCatalog.Embedding,
        shouldCancel: @escaping @Sendable () -> Bool
    ) throws -> StreamResult {
        var params = dtts_default_params()
        params.temp = -1            // < 0: mặc định của model (0,7)
        params.eos_threshold = .nan // NaN: mặc định của model (−2,0)
        params.max_sec = 20
        params.seed = seed
        params.chunk_frames = 4
        params.first_chunk = 1
        params.overlap = 0
        var stats = dtts_stats()
        let box = StreamBox(shouldCancel: shouldCancel)
        let callback: dtts_audio_cb = { pointer, count, user in
            guard let user else { return 1 }
            let box = Unmanaged<StreamBox>.fromOpaque(user).takeUnretainedValue()
            if box.shouldCancel() {
                box.cancelled = true
                return 1
            }
            if let pointer, count > 0 {
                box.samples.append(contentsOf: UnsafeBufferPointer(start: pointer, count: count))
            }
            return 0
        }
        let status = ids.withUnsafeBufferPointer { idBuffer in
            voice.samples.withUnsafeBufferPointer { voiceBuffer in
                dtts_stream(
                    handle, idBuffer.baseAddress, Int32(ids.count),
                    voiceBuffer.baseAddress, Int32(voice.frames),
                    &params, callback,
                    Unmanaged.passUnretained(box).toOpaque(), &stats
                )
            }
        }
        if box.cancelled { throw CancellationError() }
        guard status == 0 else {
            throw Failure.native("dtts_stream", lastError(handle))
        }
        return StreamResult(
            samples: box.samples, frames: Int(stats.frames),
            totalMs: stats.total_ms, audioSeconds: stats.audio_sec,
            firstAudioMs: stats.first_audio_ms
        )
    }
    #endif

    // MARK: - Cắt chunk

    /// Cắt chữ đã qua pipeline thành chunk ≤180 ký tự: ghép câu nguyên vẹn trước, câu quá
    /// dài thì cắt ở dấu ngắt `,;:` rồi khoảng trắng. Mỗi chunk thiếu dấu kết câu thì thêm
    /// "." — model cần dấu cuối để hạ giọng / dừng đúng chỗ.
    static func chunkText(_ text: String) -> [String] {
        let sentences = splitSentences(text)
        var chunks: [String] = []
        var current = ""
        for sentence in sentences {
            for piece in splitLong(sentence) {
                if current.isEmpty {
                    current = piece
                } else if current.count + 1 + piece.count <= maxChunkCharacters {
                    current += " " + piece
                } else {
                    chunks.append(current)
                    current = piece
                }
            }
        }
        if !current.isEmpty { chunks.append(current) }
        return chunks.map(ensureTerminalPunctuation)
    }

    private static func splitSentences(_ text: String) -> [String] {
        var sentences: [String] = []
        var current = ""
        for character in text {
            current.append(character)
            if ".!?…".contains(character) {
                let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { sentences.append(trimmed) }
                current = ""
            }
        }
        let tail = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty { sentences.append(tail) }
        return sentences
    }

    private static func splitLong(_ sentence: String) -> [String] {
        guard sentence.count > maxChunkCharacters else { return [sentence] }
        var pieces: [String] = []
        var rest = Substring(sentence)
        while rest.count > maxChunkCharacters {
            let window = rest.prefix(maxChunkCharacters)
            let cut = window.lastIndex(where: { ",;:".contains($0) })
                ?? window.lastIndex(where: { $0 == " " })
                ?? window.index(before: window.endIndex)
            let piece = rest[...cut].trimmingCharacters(in: .whitespaces)
            if !piece.isEmpty { pieces.append(piece) }
            rest = rest[rest.index(after: cut)...]
                .drop(while: { $0 == " " })
        }
        let tail = rest.trimmingCharacters(in: .whitespaces)
        if !tail.isEmpty { pieces.append(tail) }
        return pieces
    }

    private static func ensureTerminalPunctuation(_ chunk: String) -> String {
        guard let last = chunk.last, !".!?…".contains(last) else { return chunk }
        return chunk + "."
    }

    /// Cắt lặng đầu / cuối chunk (ngưỡng thấp, giữ đệm 20 ms) để nối chunk không hụt nhịp.
    private static func trimSilence(_ samples: [Float], sampleRate: Int) -> [Float] {
        let threshold: Float = 0.002
        guard let first = samples.firstIndex(where: { abs($0) > threshold }),
              let last = samples.lastIndex(where: { abs($0) > threshold }) else {
            return samples
        }
        let pad = sampleRate / 50
        let start = max(0, first - pad)
        let end = min(samples.count, last + pad + 1)
        return Array(samples[start..<end])
    }

    /// Không kéo gain (chưa đo mức gốc của DongLao trên máy thật); chỉ ghìm đỉnh 0,98.
    private static func clampPeak(_ samples: inout [Float]) {
        var peak: Float = 0
        for sample in samples { peak = max(peak, abs(sample)) }
        guard peak > 0.98 else { return }
        let scale = 0.98 / peak
        for index in samples.indices { samples[index] *= scale }
    }
}
