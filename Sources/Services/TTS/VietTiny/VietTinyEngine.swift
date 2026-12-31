import Foundation
import OnnxRuntimeBindings

/// Runtime ONNX của **VietTiny-TTS v0.6.1**: ba `ORTSession` (model chính int8, rhythm,
/// letters), CPU EP, **1 luồng** intra-op, tắt spinning — khuôn `ViPocketEngine`.
/// Vòng chunk khớp bản gốc (`chotu_tts.inference.onnx` + `data/vi/say.py`, `web/tts.js`):
/// rhythm đọc cả passage một lần cho `hint[1,len,96]` + `log_dur[1,len]`; model chính
/// commit 2 phoneme đầu rồi +8 mỗi vòng, cửa sổ nhìn trước 160 (`ids[pos:pos+commit+160]`,
/// hint/log_dur lát cùng cửa sổ), 11 state truyền vòng sau qua đầu ra `new_<state>`,
/// state reset mỗi passage, audio nối thô, giữa hai passage 0,2 s im lặng (4800 mẫu).
/// Passage: gộp câu kề cùng cờ tiếng Anh, tổng ≤330 ký tự phoneme nối bằng dấu cách.
/// Không tham số tốc độ gốc: WAV luôn 1,0×, tốc độ để trình phát kéo (khuôn DongLao).
final class VietTinyEngine: @unchecked Sendable {
    enum Failure: LocalizedError {
        case modelMissing
        case emptyOutput
        case voiceUnreadable(String)

        var errorDescription: String? {
            switch self {
            case .modelMissing:
                return "Chưa tải model VietTiny — mở Cài đặt TTS › Giọng đọc để tải."
            case .emptyOutput:
                return "Model VietTiny không trả về tiếng."
            case .voiceUnreadable(let id):
                return "Không đọc được file giọng VietTiny \(id) — tải lại model."
            }
        }
    }

    struct Output {
        let samples: [Float]
        let passageCount: Int
        let sentenceCount: Int
        let learnedCount: Int
    }

    /// 11 state của model chính (tên, shape, int64?) — khởi tạo 0 mỗi passage, đầu ra
    /// tương ứng tên `new_<state>` giữ nguyên ORTValue truyền vòng sau.
    private static let stateSpecs: [(name: String, shape: [Int], isInt64: Bool)] = [
        ("enc_kv", [4, 2, 1, 4, 60, 24], false),
        ("dec_kv", [4, 2, 1, 4, 122, 40], false),
        ("enc_pos", [1], true),
        ("dec_pos", [1], true),
        ("feat_buf", [1, 1, 88], false),
        ("stem_buf", [1, 88, 2], false),
        ("conv_buf", [1, 256, 44], false),
        ("phase_state", [1], false),
        ("pulse_buf", [1, 450], false),
        ("noise_buf", [1, 2550], false),
        ("ola_buf", [1, 2, 900], false)
    ]

    private let lock = NSLock()
    private var env: ORTEnv?
    private var mainSession: ORTSession?
    private var rhythmSession: ORTSession?
    private var lettersSession: ORTSession?
    private var g2p: VietTinyG2P?
    private var vocab: [String: Int64] = [:]
    private var voiceCache: [String: [Float]] = [:]

    /// Nạp 3 session + G2P + vocab nếu chưa nạp. Idempotent, gọi được ngoài main.
    func prepare() throws {
        lock.lock()
        defer { lock.unlock() }
        if mainSession != nil, g2p != nil { return }
        guard VietTinyModelStore.isInstalled else { throw Failure.modelMissing }
        let started = ProcessInfo.processInfo.systemUptime
        let env = try ORTEnv(loggingLevel: .warning)
        func session(_ file: String) throws -> ORTSession {
            let options = try ORTSessionOptions()
            try options.setIntraOpNumThreads(1)
            try options.setGraphOptimizationLevel(.all)
            // Luồng pool ngủ khi rảnh thay vì quay rỗng đốt CPU (bài học spin của VieNeu).
            try options.addConfigEntry(
                withKey: "session.intra_op.allow_spinning", value: "0"
            )
            return try ORTSession(
                env: env,
                modelPath: try VietTinyModelStore.fileURL(file).path,
                sessionOptions: options
            )
        }
        let main = try session("viettiny_int8.onnx")
        let rhythm = try session("viettiny_rhythm.onnx")
        let letters = try session("letters.onnx")
        let vocabData = try Data(contentsOf: VietTinyModelStore.fileURL("vocab.json"))
        let vocabJSON = try JSONSerialization.jsonObject(with: vocabData) as? [String: NSNumber]
        self.env = env
        mainSession = main
        rhythmSession = rhythm
        lettersSession = letters
        g2p = try VietTinyG2P.load()
        vocab = (vocabJSON ?? [:]).mapValues { $0.int64Value }
        let ms = (ProcessInfo.processInfo.systemUptime - started) * 1_000
        AppLogger.shared.log(String(
            format: "🗣️ [VietTiny] Nạp model provider=cpu threads=1 spinning=off %.0fms", ms
        ))
    }

    /// Nhả session + G2P (trình đọc rời VietTiny và không làm giọng dự phòng). Không chặn
    /// người gọi — khuôn `ViPocketEngine.release()`.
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
        lock.lock()
        defer { lock.unlock() }
        mainSession = nil
        rhythmSession = nil
        lettersSession = nil
        g2p = nil
        vocab = [:]
        voiceCache = [:]
        env = nil
    }

    /// Tổng hợp một đoạn đã qua pipeline. Chạy đồng bộ trên luồng gọi (service đưa vào
    /// `PiperSynthesisCoordinator`); huỷ kiểm giữa các passage/vòng chunk.
    func synthesize(
        prepared: OfflineTTSTextPipeline.Prepared,
        voice: VietTinyModelStore.Voice
    ) throws -> Output {
        try prepare()
        lock.lock()
        defer { lock.unlock() }
        guard let g2p else { throw Failure.modelMissing }

        // learn() của bản gốc: hỏi letters model về từ ngoài từ điển trước khi phiên âm.
        var learned = 0
        for candidate in try g2p.candidates(text: prepared.text) {
            try Task.checkCancellation()
            let sounds = try learnSounds(word: candidate.word, g2p: g2p)
            if !sounds.isEmpty {
                try g2p.setLearned(key: candidate.key, sounds: sounds)
                learned += 1
            }
        }
        let sentences = try g2p.styled(text: prepared.text)
        let passages = Self.passages(sentences)
        var samples: [Float] = []
        for (index, passage) in passages.enumerated() {
            try Task.checkCancellation()
            if index > 0 {
                samples.append(contentsOf: repeatElement(Float(0), count: 4_800))
            }
            let vector = try voiceVector(id: voice.id, englishStyle: passage.englishStyle)
            samples.append(contentsOf: try runPassage(
                ids: phonemeIDs(passage.phonemes), voiceVector: vector
            ))
        }
        guard !samples.isEmpty else { throw Failure.emptyOutput }
        return Output(
            samples: samples, passageCount: passages.count,
            sentenceCount: sentences.count, learnedCount: learned
        )
    }

    /// Gộp câu kề cùng cờ tiếng Anh, tổng ≤330 ký tự phoneme (đếm unicode scalar như
    /// `len()` Python / `[...s].length` JS), nối bằng một dấu cách — `passages()` bản gốc.
    private static func passages(
        _ sentences: [VietTinyG2P.Sentence]
    ) -> [VietTinyG2P.Sentence] {
        var out: [VietTinyG2P.Sentence] = []
        for sentence in sentences {
            if let last = out.last, last.englishStyle == sentence.englishStyle,
               last.phonemes.unicodeScalars.count + 1
                   + sentence.phonemes.unicodeScalars.count <= 330 {
                out[out.count - 1] = VietTinyG2P.Sentence(
                    phonemes: last.phonemes + " " + sentence.phonemes,
                    englishStyle: last.englishStyle
                )
            } else {
                out.append(sentence)
            }
        }
        return out
    }

    /// `[0] + vocab[scalar]… + [0]`; scalar không có trong vocab bỏ qua (bản gốc duyệt
    /// từng ký tự Python/JS, ở đây từng unicode scalar).
    private func phonemeIDs(_ phonemes: String) -> [Int64] {
        [0] + phonemes.unicodeScalars.compactMap { vocab[String($0)] } + [0]
    }

    /// Vector giọng 352 float; câu tiếng Anh thay 96 float đầu bằng `voices/en/<id>.bin`.
    private func voiceVector(id: String, englishStyle: Bool) throws -> [Float] {
        let cacheKey = englishStyle ? "\(id)|en" : id
        if let cached = voiceCache[cacheKey] { return cached }
        func floats(_ english: Bool, count: Int) throws -> [Float] {
            let url = try VietTinyModelStore.voiceURL(id: id, englishStyle: english)
            guard let data = try? Data(contentsOf: url), data.count == count * 4 else {
                throw Failure.voiceUnreadable(id)
            }
            var values = [Float](repeating: 0, count: count)
            _ = values.withUnsafeMutableBytes { data.copyBytes(to: $0) }
            return values
        }
        var vector = try floats(false, count: VietTinyModelStore.voiceDimension)
        if englishStyle {
            let style = try floats(true, count: VietTinyModelStore.englishStyleDimension)
            vector.replaceSubrange(0..<style.count, with: style)
        }
        voiceCache[cacheKey] = vector
        return vector
    }

    /// Hỏi `letters.onnx` một từ OOV: input `letters` int64[1,t] theo bảng
    /// `"\0abcdefghijklmnopqrstuvwxyz'"`, output `sounds` float[1,u,62]; argmax từng bước,
    /// bỏ 0 (blank), gộp lặp CTC, map `sounds[best-1]` — đúng `learn()` bản gốc.
    private func learnSounds(word: String, g2p: VietTinyG2P) throws -> String {
        guard let lettersSession else { throw Failure.modelMissing }
        let alphabet = Array("\0abcdefghijklmnopqrstuvwxyz'".unicodeScalars)
        let ids: [Int64] = word.unicodeScalars.map { scalar in
            // Bản gốc cho `’` index -1 (LETTERS.indexOf); ở đây quy về `'` cho model.
            if scalar == "\u{2019}" { return 27 }
            return Int64(alphabet.firstIndex(of: scalar) ?? 0)
        }
        let input = try VietTinyTensor.int64(ids, shape: [1, ids.count])
        let outputs = try lettersSession.run(
            withInputs: ["letters": input.value], outputNames: ["sounds"], runOptions: nil
        )
        _ = input.buffer
        guard let value = outputs["sounds"] else { return "" }
        let data = try VietTinyTensor.floats(of: value)
        let shape = VietTinyTensor.shape(of: value)
        let classes = shape.count == 3 ? shape[2] : 62
        guard classes > 1, data.count % classes == 0 else { return "" }
        var out = ""
        var last = 0
        for step in 0..<(data.count / classes) {
            var best = 0
            for candidate in 1..<classes
            where data[step * classes + candidate] > data[step * classes + best] {
                best = candidate
            }
            if best != 0, best != last, best - 1 < g2p.sounds.count {
                out += g2p.sounds[best - 1]
            }
            last = best
        }
        return out
    }

    /// Một passage: rhythm một lần, rồi vòng chunk commit 2, +8 mỗi vòng, nhìn trước 160.
    private func runPassage(ids: [Int64], voiceVector: [Float]) throws -> [Float] {
        guard let mainSession, let rhythmSession else { throw Failure.modelMissing }
        let voiceBox = try VietTinyTensor.float(
            voiceVector, shape: [1, VietTinyModelStore.voiceDimension]
        )
        let phonemesBox = try VietTinyTensor.int64(ids, shape: [1, ids.count])
        let rhythmOutputs = try rhythmSession.run(
            withInputs: ["phonemes": phonemesBox.value, "voice_vec": voiceBox.value],
            outputNames: ["hint", "log_dur"],
            runOptions: nil
        )
        _ = phonemesBox.buffer
        guard let hintValue = rhythmOutputs["hint"],
              let logDurValue = rhythmOutputs["log_dur"] else {
            throw Failure.emptyOutput
        }
        let hint = try VietTinyTensor.floats(of: hintValue)
        let logDur = try VietTinyTensor.floats(of: logDurValue)
        let hintDim = ids.isEmpty ? 96 : hint.count / ids.count

        var states: [String: ORTValue] = [:]
        var stateBoxes: [VietTinyTensor.Box] = []
        for spec in Self.stateSpecs {
            let box = try VietTinyTensor.zeros(shape: spec.shape, isInt64: spec.isInt64)
            states[spec.name] = box.value
            stateBoxes.append(box)
        }

        var samples: [Float] = []
        var pos = 0
        var chunk = 2
        while pos < ids.count {
            try Task.checkCancellation()
            let commit = min(chunk, ids.count - pos)
            let window = Array(ids[pos..<min(ids.count, pos + commit + 160)])
            let chunkBox = try VietTinyTensor.int64(window, shape: [1, window.count])
            let commitBox = try VietTinyTensor.int64([Int64(commit)], shape: [1])
            let hintBox = try VietTinyTensor.float(
                Array(hint[(pos * hintDim)..<((pos + window.count) * hintDim)]),
                shape: [1, window.count, hintDim]
            )
            let logDurBox = try VietTinyTensor.float(
                Array(logDur[pos..<(pos + window.count)]), shape: [1, window.count]
            )
            var inputs: [String: ORTValue] = [
                "phoneme_chunk": chunkBox.value,
                "voice_vec": voiceBox.value,
                "commit_len": commitBox.value,
                "hint": hintBox.value,
                "log_dur": logDurBox.value
            ]
            for (name, value) in states { inputs[name] = value }
            let outputs = try mainSession.run(
                withInputs: inputs,
                outputNames: Set(["audio_chunk"] + Self.stateSpecs.map { "new_\($0.name)" }),
                runOptions: nil
            )
            _ = [chunkBox, commitBox, hintBox, logDurBox, voiceBox].map { $0.buffer }
            _ = stateBoxes.map { $0.buffer }
            if let audio = outputs["audio_chunk"] {
                samples.append(contentsOf: try VietTinyTensor.floats(of: audio))
            }
            for spec in Self.stateSpecs {
                if let next = outputs["new_\(spec.name)"] { states[spec.name] = next }
            }
            pos += commit
            chunk += 8
        }
        return samples
    }
}
