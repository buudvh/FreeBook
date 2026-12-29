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
/// trong file mmap, không nạp 60 MB vào RAM), `kv_f16 = 1` (KV cache nửa bộ nhớ).
/// Tham số sinh: `temp < 0` + `eos_threshold = NaN` = mặc định của model, seed cố định
/// (đọc lại cùng đoạn ra cùng tiếng, đệm tiếng không lệch), `overlap = 0` (callback chạy
/// trên chính luồng gọi — đơn giản và an toàn), `chunk_frames = 16`, `first_chunk = 1`
/// (ramp 1 → 2 → 16 khung/decoder call: tiếng đầu vẫn ra sớm, các call sau gộp 16 khung
/// = 1,28 s tiếng để bớt overhead mỗi decoder call; đo trước trên VM giảm ~13%
/// ms/khung so chunk 4 — bench lại 2026-12-19 trên VM dùng chung quá nhiễu, trung vị
/// chunk 4/8/16 ngang nhau, cùng số khung/mẫu/đỉnh tiếng ở mọi chunk),
/// trần 20 s/chunk (`max_sec`). App gom trọn chunk mới phát nên chunk lớn không thêm
/// độ trễ nghe; huỷ vẫn kiểm ở mỗi callback decoder.
///
/// ## Runtime đã vá để bớt CPU (1.3.1418, `Scripts/ci/donglao_patches/dtts-lm-energy.patch`)
/// Mẫu giọng (41–62 khung) chỉ chạy qua LM **một lần mỗi giọng**: phím/giá trị của nó nằm
/// nguyên đầu KV cache giữa các chunk, chunk sau chỉ nạp phoneme. Trọng số q8 của LM xếp lại
/// theo bố cục dotprod (`CPU_REPACK`, thêm ~28 MB RAM), GELU chạy NEON.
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

    deinit { releaseLocked() }

    /// Nạp engine + từ điển + embedding giọng nếu chưa nạp. Idempotent, gọi ngoài main.
    /// Giọng chưa tải ⇒ `Failure.voiceMissing` (service tải lười trước khi gọi).
    func prepare(voiceID: String) throws {
        lock.lock()
        defer { lock.unlock() }
        try prepareLocked(voiceID: voiceID)
        DongLaoCoreMLRoute.loadSessionIfVerified()
    }

    /// Nhả engine + từ điển + cache giọng (trình đọc rời DongLao, không làm giọng dự phòng).
    /// **Không chặn người gọi**: lượt tổng hợp đang chạy giữ `lock` tới hết chunk, chờ nó
    /// trên main là đứng UI (khuôn ViPocket) ⇒ việc nhả xếp ngoài main.
    func release() {
        DispatchQueue.global(qos: .utility).async { [self] in releaseLocked() }
    }

    /// Như `release()` nhưng chờ nhả xong — đường xoá file model phải chờ.
    func releaseAndWait() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async { [self] in
                releaseLocked()
                continuation.resume()
            }
        }
    }

    private func releaseLocked() {
        DongLaoCoreMLRoute.releaseSession(reason: "nhả engine DongLao")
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
        /// Số chunk chữ đi decoder Core ML / ggml (lỗi Core ML lui ggml tính vào ggml) —
        /// log A/B của service; `generateMs`/`decodeMs` chỉ cộng chunk Core ML.
        let coreMLChunks: Int
        let ggmlChunks: Int
        let generateMs: Double
        let decodeMs: Double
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
        // Đã verified mà session chưa nạp (mở app lại / vừa nhả vì thiếu RAM): nạp từ
        // cache ngay tại đây (~0,2 s, không biên dịch). Chưa verified thì bỏ qua, đọc
        // ggml; việc tải + biên dịch + tự kiểm chạy nền qua `prepareIfNeeded`.
        DongLaoCoreMLRoute.loadSessionIfVerified()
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
        var coreMLChunks = 0
        var ggmlChunks = 0
        var generateMs = 0.0
        var decodeMs = 0.0
        for (index, chunk) in chunks.enumerated() {
            if shouldCancel() { throw CancellationError() }
            let phonemes = dictionary.phonemize(text: chunk)
            let (ids, chunkDropped) = try Self.phonemeIDs(handle: handle, phonemes: phonemes)
            dropped += chunkDropped
            guard !ids.isEmpty else { continue }
            let result = try Self.synthesizeChunk(
                handle: handle, ids: ids, voice: voice, shouldCancel: shouldCancel
            )
            if result.isCoreML {
                coreMLChunks += 1
                generateMs += result.generateMs
                decodeMs += result.decodeMs
            } else {
                ggmlChunks += 1
            }
            Self.logChunkRoute(result)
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
            nativeAudioSeconds: audioSeconds, firstAudioMs: firstAudioMs,
            coreMLChunks: coreMLChunks, ggmlChunks: ggmlChunks,
            generateMs: generateMs, decodeMs: decodeMs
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
    static func lastError(_ handle: OpaquePointer?) -> String {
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

    struct StreamResult {
        let samples: [Float]
        let frames: Int
        let totalMs: Double
        let audioSeconds: Double
        let firstAudioMs: Double
        /// Chunk này đi decoder Core ML (latent ggml + decode Core ML) hay ggml trọn gói.
        var isCoreML = false
        /// Chỉ chunk Core ML: thời gian LM sinh latent / decoder Core ML giải mã.
        var generateMs = 0.0
        var decodeMs = 0.0
        /// Phần nạp phoneme (+ mẫu giọng ở lượt đầu của giọng) nằm trong `generateMs`.
        var prefillMs = 0.0
    }

    /// Tham số sinh dùng chung hai route (cùng seed ⇒ cùng latent, lui route không đổi tiếng).
    static func synthParams() -> dtts_params {
        var params = dtts_default_params()
        params.temp = -1            // < 0: mặc định của model (0,7)
        params.eos_threshold = .nan // NaN: mặc định của model (−2,0)
        params.max_sec = 20
        params.seed = seed
        params.chunk_frames = 16
        params.first_chunk = 1
        params.overlap = 0
        return params
    }


    static func stream(
        handle: OpaquePointer,
        ids: [Int32],
        voice: DongLaoVoiceCatalog.Embedding,
        shouldCancel: @escaping @Sendable () -> Bool
    ) throws -> StreamResult {
        var params = synthParams()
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
            firstAudioMs: stats.first_audio_ms, isCoreML: false,
            generateMs: stats.generate_ms,
            decodeMs: max(0, stats.total_ms - stats.generate_ms),
            prefillMs: stats.prefill_ms
        )
    }
    #endif
}
