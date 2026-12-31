import AVFoundation
import Foundation

/// **Tạo mẫu clone từ giọng TTS khác** (1.3.1394, anh Bửu yêu cầu): tổng hợp đoạn văn mẫu bằng một giọng
/// nguồn bất kỳ app đã hỗ trợ thành file WAV tạm, rồi sheet clone dùng như file chọn tay — tiền xử lý của
/// trình đích giữ nguyên (DongLao chọn đoạn 5 s + chuẩn hoá −23 dBFS; Nano cắt lặng + khử nhiễu, style 5 s
/// đầu + x-vector tới 30 s; Turbo cắt lặng + khử nhiễu, cắt 7,9 s).
///
/// - Nguồn: ext TTS đã cài (online, vd g.tts), Siri/giọng hệ thống (ghi thành file bằng
///   `AVSpeechSynthesizer.write`), và mọi trình offline trong `OfflineTTSRegistry` (NghiTTS, VieNeu
///   Nano/Turbo, vtts, ViPocket, VietTiny, DongLao — preset lẫn clone) nên trình/giọng mới tự xuất hiện theo sổ
///   đăng ký + danh mục giọng sẵn có, không khai báo tay từng màn.
/// - Giọng chưa sẵn sàng (chưa tải model/giọng) vẫn liệt kê kèm lý do; tải ngay trong sheet chọn giọng
///   (`TTSSourceVoiceRows`). Chọn trình online thì nạp danh sách giọng ngay, tiếng chỉ gọi mạng khi bấm tạo.
/// - Tổng hợp từng câu rồi nối, cắt lặng hai đầu mỗi câu (giữ 0,08 s) + chèn 0,25 s giữa câu; ext online
///   giới hạn ký tự mỗi request nên câu dài tự chia nhỏ ≤180 ký tự. Huỷ được giữa các câu.
enum CloneSampleSynthesizer {
    /// Trình đích của mẫu — quyết định đoạn văn mặc định + ngưỡng cảnh báo ngắn.
    enum Target: String, Sendable {
        case donglao
        case nano
        case turbo
        case both

        /// Đoạn văn mẫu mặc định: tiếng Việt giàu âm vị, đủ thanh điệu + phụ âm đầu/cuối, câu kể tự
        /// nhiên như đọc truyện, tránh số/ký tự đặc biệt/tên riêng khó đọc. DongLao/Turbo ~44 từ
        /// (8–10 s: DongLao quét đoạn 5 s tốt nhất, Turbo lấy ~8 s); Nano/Cả hai ~71 từ (15–20 s cho
        /// x-vector, câu đầu nói liền mạch phủ 5 s đầu làm style).
        var defaultText: String {
            let head = "Sáng sớm, gió nhẹ thổi qua hàng tre xanh bên dòng sông, mang theo hương lúa chín "
                + "và tiếng chim hót khắp đồng quê. Bà cụ ngồi trước hiên nhà kể chuyện xưa cho lũ trẻ "
                + "nghe bằng giọng chậm rãi và ấm áp."
            switch self {
            case .donglao, .turbo:
                return head
            case .nano, .both:
                return head + " Khi chiều xuống, mọi người trở về nhà, quây quần bên mâm cơm nóng, "
                    + "chia nhau những câu chuyện vui buồn của một ngày dài đã qua."
            }
        }

        var minimumWords: Int { self == .nano || self == .both ? 60 : 35 }
        var minimumSeconds: Double { self == .nano || self == .both ? 15 : 8 }

        private var defaultsKey: String { "cloneSampleText.\(rawValue)" }

        /// Đoạn văn anh sửa lần cuối cho trình đích này; chưa sửa ⇒ mặc định.
        var text: String {
            let saved = UserDefaults.standard.string(forKey: defaultsKey)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return saved.isEmpty ? defaultText : saved
        }

        func saveText(_ text: String) {
            UserDefaults.standard.set(text, forKey: defaultsKey)
        }
    }

    /// Ước lượng thời lượng đọc (giây) theo tốc độ giọng nguồn ~4,3 âm tiết/giây.
    static func estimatedSeconds(_ text: String) -> Double {
        Double(wordCount(text)) / 4.3
    }

    static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace }).count
    }

    struct Option: Identifiable, Hashable, Sendable {
        enum Kind: Hashable, Sendable {
            case siri(identifier: String)
            /// `resolveVoice`: danh sách giọng ext chưa nạp ⇒ nạp lúc bấm tạo rồi lấy giọng đã chọn/mặc định.
            case ext(packageId: String, localPath: String, configJson: String, voiceId: String, resolveVoice: Bool)
            case nghi(voiceId: String)
            case vieneuNano(voiceId: String)
            case vieneuTurbo(voiceId: String)
            case vtts(voiceId: String)
            case vipocket(voiceId: String)
            case viettiny(voiceId: String)
            case donglao(voiceId: String)
        }

        let id: String
        let engineTitle: String
        let voiceName: String
        let detail: String
        let isOnline: Bool
        /// Lý do chưa dùng được (chưa tải model/giọng…); `nil` = sẵn sàng.
        let notReadyReason: String?
        let kind: Kind
        /// `false` = ext chưa nạp danh sách giọng, `voiceName` chỉ là tên giả ("Giọng mặc
        /// định/đã chọn") — sheet không tự điền tên clone từ tên giả; tên thật lấy lúc tạo
        /// mẫu (`Result.sourceVoiceName`, 1.3.1395).
        var isNameResolved = true

        var isReady: Bool { notReadyReason == nil }
        var label: String { "\(engineTitle) · \(voiceName)" }
    }

    enum Failure: LocalizedError {
        case notReady(String)
        case emptyText
        case emptyAudio
        case readerPlaying

        var errorDescription: String? {
            switch self {
            case .notReady(let reason): return reason
            case .emptyText: return "Đoạn văn mẫu đang trống."
            case .emptyAudio: return "Giọng nguồn không tạo ra tiếng."
            case .readerPlaying: return "Truyện đang đọc — tạm dừng rồi tạo mẫu."
            }
        }
    }

    struct Result: Sendable {
        let url: URL
        let seconds: Double
        let sourceLabel: String
        /// Tên thật của giọng nguồn (ext chưa nạp danh sách ⇒ tên sau khi resolve lúc tạo
        /// mẫu) — sheet tự điền tên clone từ tên này.
        let sourceVoiceName: String
    }

    // MARK: - Tổng hợp

    /// Tổng hợp `text` bằng giọng nguồn thành WAV tạm. Chạy ngoài main; huỷ qua `Task` của bên gọi.
    static func synthesize(_ option: Option, text: String) async throws -> Result {
        if let reason = option.notReadyReason { throw Failure.notReady(reason) }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw Failure.emptyText }
        let readerPlaying = await TTSManager.shared.isPlaying
        guard !readerPlaying else { throw Failure.readerPlaying }
        let started = ProcessInfo.processInfo.systemUptime
        // Ext chưa nạp danh sách giọng: resolve giọng thật một lần trước vòng chunk (chỉ
        // tới đây, đã bấm tạo, mới chạy script giọng của tiện ích — có thể gọi mạng).
        let option = try await resolvedOption(option)
        let chunks = chunks(of: trimmed, maxCharacters: option.isOnline ? 180 : 400)
        var samples: [Float] = []
        var sampleRate = 0.0
        for (index, chunk) in chunks.enumerated() {
            try Task.checkCancellation()
            let decoded: VieNeuAudioResampler.Decoded
            do {
                decoded = try await synthesizeChunk(option, text: chunk)
            } catch {
                await cleanUpAfterUse(option)
                throw error
            }
            if sampleRate == 0 { sampleRate = decoded.sampleRate }
            var part = try VieNeuAudioResampler.resample(decoded.samples, from: decoded.sampleRate, to: sampleRate)
            part = trimSilence(part, sampleRate: sampleRate)
            guard !part.isEmpty else { continue }
            if index > 0, !samples.isEmpty {
                samples += [Float](repeating: 0, count: Int(sampleRate * 0.25))
            }
            samples += part
        }
        await cleanUpAfterUse(option)
        guard sampleRate > 0, !samples.isEmpty else { throw Failure.emptyAudio }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("clone-sample-\(UUID().uuidString).wav")
        try WAVEncoder.encodePCM16(samples: samples, sampleRate: Int(sampleRate.rounded()), channels: 1)
            .write(to: url, options: .atomic)
        let seconds = Double(samples.count) / sampleRate
        AppLogger.shared.log(
            "🎙️ [CloneSample] Mẫu từ \(option.label): \(String(format: "%.1f", seconds)) s, "
                + "\(chunks.count) đoạn, \(String(format: "%.0f", (ProcessInfo.processInfo.systemUptime - started) * 1_000)) ms"
        )
        return Result(
            url: url, seconds: seconds, sourceLabel: option.label,
            sourceVoiceName: option.voiceName
        )
    }

    /// Ext chưa resolve (`resolveVoice`): nạp danh sách giọng, lấy giọng đã chọn còn trong
    /// danh sách, không thì giọng đầu tiên; tên thật = `name` của giọng, thiếu ⇒ `id`.
    /// Giọng khác trả nguyên `option`.
    private static func resolvedOption(_ option: Option) async throws -> Option {
        guard case .ext(let packageId, let localPath, let configJson, let voiceId, true) = option.kind else {
            return option
        }
        let catalog = await ExtensionLibraryRepository.shared.catalog
        let ext = catalog.first { $0.packageId == packageId }
        let raw = try await ExtensionManager.shared.ttsVoices(
            localPath: localPath, downloadUrl: ext?.downloadUrl ?? "", configJson: configJson
        )
        let voices = raw.compactMap { dict -> (id: String, name: String)? in
            guard let id = dict["id"], !id.isEmpty else { return nil }
            let name = dict["name"].flatMap { $0.isEmpty ? nil : $0 } ?? id
            return (id, name)
        }
        let picked = voices.first { $0.id == voiceId } ?? voices.first
        return Option(
            id: option.id, engineTitle: option.engineTitle,
            voiceName: picked?.name ?? voiceId, detail: option.detail,
            isOnline: option.isOnline, notReadyReason: option.notReadyReason,
            kind: .ext(
                packageId: packageId, localPath: localPath, configJson: configJson,
                voiceId: picked?.id ?? voiceId, resolveVoice: false
            ),
            isNameResolved: true
        )
    }

    /// Trả engine nguồn về trạng thái trình đọc như đường thử giọng: VieNeu nạp lại model của trình
    /// đọc, vtts/ViPocket/VietTiny/DongLao nhả runtime nếu trình đọc không dùng, NghiTTS nạp lại giọng trình đọc.
    /// `VideoDubbingEngine` cũng gọi khi thôi thuyết minh.
    @MainActor
    static func cleanUpAfterUse(_ option: Option) {
        let tts = TTSManager.shared
        switch option.kind {
        case .vieneuNano:
            tts.restoreVieNeuEngines(afterUsing: .nano, reason: "tạo mẫu clone")
        case .vieneuTurbo:
            tts.restoreVieNeuEngines(afterUsing: .turbo, reason: "tạo mẫu clone")
        case .vtts:
            tts.releaseVttsRuntimeIfUnused(reason: "Đã tạo mẫu clone từ vtts")
        case .vipocket:
            tts.releaseViPocketRuntimeIfUnused(reason: "Đã tạo mẫu clone từ ViPocket")
        case .viettiny:
            tts.releaseVietTinyRuntimeIfUnused(reason: "Đã tạo mẫu clone từ VietTiny")
        case .donglao:
            tts.releaseDongLaoRuntimeIfUnused(reason: "Đã tạo mẫu clone từ DongLao")
        case .nghi(let voiceId):
            if tts.tool == "nghitts", voiceId.toASCIIID != tts.selectedVoice.toASCIIID {
                tts.scheduleNghiWarmUp()
            }
        case .siri, .ext:
            break
        }
    }

    static func synthesizeChunk(_ option: Option, text: String) async throws -> VieNeuAudioResampler.Decoded {
        switch option.kind {
        case .siri(let identifier):
            return try await SiriSampleWriter.write(text: text, identifier: identifier)
        case .ext(_, let localPath, let configJson, let voice, _):
            // Giọng ext đã resolve một lần ở `resolvedOption` trước vòng chunk.
            let extService = await TTSManager.shared.extService
            let data = try await RemoteTTSAttemptPolicy.withRetry(maxAttempts: 2) {
                try await extService.synthesizeData(
                    text: text, voice: voice, localPath: localPath, configJson: configJson
                )
            }
            return try decode(data)
        case .nghi(let voiceId):
            guard let service = await TTSManager.shared.nghiTTSService else {
                throw Failure.notReady("Chưa khởi tạo được engine NghiTTS.")
            }
            return try decode(try await service.synthesize(text: text, voice: voiceId, speed: 1.0))
        case .vieneuNano(let voiceId):
            guard let service = VieNeuTTSService.shared else {
                throw Failure.notReady("Không dựng được engine VieNeu Nano.")
            }
            if !service.isPrepared { try await service.prepare(voice: voiceId) }
            return try decode(try await service.synthesizeWithDuration(
                text: text, voice: voiceId, speed: 1.0, boundaryKind: .paragraphEnd, priority: .demand
            ).data)
        case .vieneuTurbo(let voiceId):
            guard let service = VieNeuTurboTTSService.shared else {
                throw Failure.notReady("Không dựng được engine VieNeu Turbo.")
            }
            return try decode(try await service.synthesizeWithDuration(
                text: text, voice: voiceId, speed: 1.0, boundaryKind: .paragraphEnd, priority: .demand
            ).data)
        case .vtts(let voiceId):
            return try decode(try await VttsTTSService.shared.synthesize(
                text: text, voice: voiceId, speed: 1.0, boundaryKind: .paragraphEnd,
                priority: .demand, requestID: UUID(), synthesisKey: nil
            ))
        case .vipocket(let voiceId):
            return try decode(try await ViPocketTTSService.shared.synthesize(
                text: text, voice: voiceId, speed: 1.0, boundaryKind: .paragraphEnd,
                priority: .demand, requestID: UUID(), synthesisKey: nil
            ))
        case .viettiny(let voiceId):
            return try decode(try await VietTinyTTSService.shared.synthesize(
                text: text, voice: voiceId, speed: 1.0, boundaryKind: .paragraphEnd,
                priority: .demand, requestID: UUID(), synthesisKey: nil
            ))
        case .donglao(let voiceId):
            return try decode(try await DongLaoTTSService.shared.synthesize(
                text: text, voice: voiceId, speed: 1.0, boundaryKind: .paragraphEnd,
                priority: .demand, requestID: UUID(), synthesisKey: nil
            ))
        }
    }

    /// Chia theo câu, gộp câu ngắn tới trần ký tự; câu dài hơn trần thì chia ở dấu phẩy/khoảng trắng.
    static func chunks(of text: String, maxCharacters: Int) -> [String] {
        var sentences: [String] = []
        var current = ""
        for character in text {
            current.append(character)
            if ".!?…".contains(character) {
                sentences.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            }
        }
        if !current.trimmingCharacters(in: .whitespaces).isEmpty {
            sentences.append(current.trimmingCharacters(in: .whitespaces))
        }
        var result: [String] = []
        for sentence in sentences where !sentence.isEmpty {
            if sentence.count > maxCharacters {
                var rest = sentence
                while rest.count > maxCharacters {
                    let limit = rest.index(rest.startIndex, offsetBy: maxCharacters)
                    let cut = rest[..<limit].lastIndex(of: ",") ?? rest[..<limit].lastIndex(of: " ") ?? limit
                    result.append(String(rest[..<cut]).trimmingCharacters(in: .whitespaces))
                    rest = String(rest[cut...]).trimmingCharacters(in: .whitespaces)
                }
                if !rest.isEmpty { result.append(rest) }
            } else if let last = result.last, last.count + 1 + sentence.count <= maxCharacters {
                result[result.count - 1] = last + " " + sentence
            } else {
                result.append(sentence)
            }
        }
        return result
    }

    private static func decode(_ data: Data) throws -> VieNeuAudioResampler.Decoded {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("clone-sample-part-\(UUID().uuidString).audio")
        try data.write(to: url, options: .atomic)
        defer { try? FileManager.default.removeItem(at: url) }
        return try VieNeuAudioResampler.loadMono(url: url)
    }

    /// Cắt lặng hai đầu một câu (ngưỡng −50 dBFS, giữ đệm 0,08 s) để nối câu không chồng khoảng lặng.
    static func trimSilence(_ samples: [Float], sampleRate: Double) -> [Float] {
        let threshold: Float = 0.0032
        guard let first = samples.firstIndex(where: { abs($0) > threshold }),
              let last = samples.lastIndex(where: { abs($0) > threshold }) else { return [] }
        let pad = Int(sampleRate * 0.08)
        return Array(samples[max(0, first - pad)...min(samples.count - 1, last + pad)])
    }
}
