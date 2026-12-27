import AVFoundation
import Foundation

/// Đưa giọng **chỉ có trên máy** vào bản sao lưu: giọng clone VieNeu Nano / Turbo, giọng clone DongLao, giọng `.vtts` tự nhập.
///
/// Luôn đi kèm, không có `BackupScope` riêng (thêm case làm bản app cũ đọc manifest lỗi, như playlist). Model và giọng tải
/// được từ kho dữ liệu của app thì không gói. Giọng NghiTTS tự nhập nặng ~60 MB nên cũng không gói ở đây.
///
/// ```text
/// voices/nano/voices_custom.json + samples/<mẫu>
/// voices/turbo/voices_custom.json + <id>/{ref_codes.txt, speaker.emb.txt, <mẫu>}
/// voices/donglao/index.json + <id>.npy
/// voices/vtts/<tên>.vtts
/// ```
///
/// Mẫu thu âm chỉ cần để tạo lại giọng ⇒ WAV nén sang AAC, và `sampleFileName` trong danh sách đổi theo. Lỗi ở một loại
/// không làm hỏng lượt sao lưu, chỉ log `❌`.
enum BackupVoiceArchiver {
    static let nanoFolder = BackupPaths.voicesFolder + "/nano"
    static let turboFolder = BackupPaths.voicesFolder + "/turbo"
    static let dongLaoFolder = BackupPaths.voicesFolder + "/donglao"
    static let vttsFolder = BackupPaths.voicesFolder + "/vtts"
    static let indexFileName = "voices_custom.json"
    static let dongLaoIndexFileName = "index.json"
    static let samplesFolderName = "samples"

    /// Giọng cũ có thể giữ nguyên cả file người dùng chọn. Mẫu lớn hơn mức này thì bỏ mẫu, vẫn giữ giọng.
    private static let maxSampleBytes: Int64 = 3 * 1024 * 1024
    private static let losslessExtensions: Set<String> = ["wav", "aif", "aiff", "caf"]

    // MARK: - Sao lưu

    static func stage(into staging: URL) {
        var counts: [String] = []
        for (label, step) in [("Nano", stageNano), ("Turbo", stageTurbo), ("DongLao", stageDongLao), ("vtts", stageVtts)] {
            do {
                let count = try step(staging)
                if count > 0 { counts.append("\(count) \(label)") }
            } catch {
                AppLogger.shared.log("❌ [Backup] Không sao lưu được giọng \(label): \(error.localizedDescription)")
            }
        }
        if !counts.isEmpty {
            AppLogger.shared.log("💾 [Backup] Đã sao lưu giọng: \(counts.joined(separator: ", "))")
        }
    }

    private static func stageNano(_ staging: URL) throws -> Int {
        let store = VieNeuCustomVoiceStore(rootURL: try VieNeuModelStore().rootURL)
        var records = try store.load()
        guard !records.isEmpty else { return 0 }
        for index in records.indices {
            records[index].sampleFileName = stageSample(
                store.sampleURL(for: records[index]), folder: "\(nanoFolder)/\(samplesFolderName)", into: staging
            )
        }
        try BackupZipArchive.stage(
            data: try JSONEncoder().encode(records), entryName: "\(nanoFolder)/\(indexFileName)", in: staging
        )
        return records.count
    }

    private static func stageTurbo(_ staging: URL) throws -> Int {
        let modelStore = try VieNeuTurboModelStore()
        let store = VieNeuTurboCustomVoiceStore(modelStore: modelStore)
        var records = try store.load().filter { modelStore.hasVoice(voiceId: $0.id) }
        guard !records.isEmpty else { return 0 }
        for index in records.indices {
            let id = records[index].id
            for url in [modelStore.referenceCodesURL(voiceId: id), modelStore.speakerEmbeddingURL(voiceId: id)] {
                try BackupZipArchive.stage(fileAt: url, entryName: "\(turboFolder)/\(id)/\(url.lastPathComponent)", in: staging)
            }
            records[index].sampleFileName = stageSample(
                store.sampleURL(for: records[index]), folder: "\(turboFolder)/\(id)", into: staging
            )
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try BackupZipArchive.stage(
            data: try encoder.encode(records), entryName: "\(turboFolder)/\(indexFileName)", in: staging
        )
        return records.count
    }

    private static func stageDongLao(_ staging: URL) throws -> Int {
        let records = DongLaoClonedVoiceStore.records()
        guard !records.isEmpty else { return 0 }
        for record in records {
            let url = try DongLaoClonedVoiceStore.voiceURL(voiceID: record.id)
            try BackupZipArchive.stage(fileAt: url, entryName: "\(dongLaoFolder)/\(url.lastPathComponent)", in: staging)
        }
        try BackupZipArchive.stage(
            data: try JSONEncoder().encode(records), entryName: "\(dongLaoFolder)/\(dongLaoIndexFileName)", in: staging
        )
        return records.count
    }

    private static func stageVtts(_ staging: URL) throws -> Int {
        let files = vttsFiles()
        for url in files {
            try BackupZipArchive.stage(fileAt: url, entryName: "\(vttsFolder)/\(url.lastPathComponent)", in: staging)
        }
        return files.count
    }

    private static func vttsFiles() -> [URL] {
        guard let directory = VttsImportedVoiceRepository.directoryURL else { return [] }
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
        )) ?? []
        return files.filter { VttsImportedVoiceRepository.isSafeFileName($0.lastPathComponent) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    // MARK: - Mẫu thu âm

    /// Trả tên file mẫu trong archive; `nil` khi không có mẫu, mẫu quá lớn hoặc không chép được.
    private static func stageSample(_ source: URL?, folder: String, into staging: URL) -> String? {
        guard let source else { return nil }
        var file = source
        var temporary: URL?
        if losslessExtensions.contains(source.pathExtension.lowercased()), let compressed = compressedSample(source) {
            file = compressed
            temporary = compressed
        }
        defer { if let temporary { try? FileManager.default.removeItem(at: temporary) } }
        guard BackupPaths.fileSize(at: file) <= maxSampleBytes else {
            AppLogger.shared.log("💾 [Backup] Mẫu giọng quá lớn, chỉ sao lưu giọng")
            return nil
        }
        let name = "\(source.deletingPathExtension().lastPathComponent).\(file.pathExtension)"
        do {
            try BackupZipArchive.stage(fileAt: file, entryName: "\(folder)/\(name)", in: staging)
            return name
        } catch {
            AppLogger.shared.log("❌ [Backup] Không chép được mẫu giọng: \(error.localizedDescription)")
            return nil
        }
    }

    /// WAV → AAC `.m4a` ở thư mục tạm. `nil` = nén không được hoặc không nhỏ hơn ⇒ dùng file gốc.
    private static func compressedSample(_ source: URL) -> URL? {
        let target = FileManager.default.temporaryDirectory
            .appendingPathComponent("voice-sample-\(UUID().uuidString).m4a", isDirectory: false)
        do {
            try encodeAAC(from: source, to: target)
            let size = BackupPaths.fileSize(at: target)
            if size > 0, size < BackupPaths.fileSize(at: source) { return target }
        } catch {
            AppLogger.shared.log("❌ [Backup] Không nén được mẫu giọng, giữ file gốc: \(error.localizedDescription)")
        }
        try? FileManager.default.removeItem(at: target)
        return nil
    }

    /// `AVAudioFile` ghi nốt phần đuôi khi được giải phóng ⇒ hàm riêng, ra khỏi hàm là file đã đóng.
    private static func encodeAAC(from source: URL, to target: URL) throws {
        let input = try AVAudioFile(forReading: source)
        let format = input.processingFormat
        let output = try AVAudioFile(forWriting: target, settings: [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: Int(format.channelCount),
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ])
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 32_768) else {
            throw CocoaError(.fileWriteUnknown)
        }
        while input.framePosition < input.length {
            try input.read(into: buffer)
            guard buffer.frameLength > 0 else { break }
            try output.write(from: buffer)
        }
    }

    // MARK: - Dấu vân tay

    /// Cho `BackupLibraryFingerprint`: tên, cỡ, mốc sửa của mọi file giọng sẽ gói (thêm / xoá / đổi tên giọng đều đổi).
    static func fingerprintData() -> Data {
        var files = vttsFiles()
        if let directory = (try? VieNeuModelStore()).map({ VieNeuCustomVoiceStore(rootURL: $0.rootURL).directoryURL }) {
            files.append(directory.appendingPathComponent(indexFileName))
        }
        if let directory = (try? VieNeuTurboModelStore())?.customVoicesURL {
            files.append(directory.appendingPathComponent(VieNeuTurboCustomVoiceStore.indexFileName))
        }
        if let directory = try? DongLaoClonedVoiceStore.directoryURL() {
            files.append(directory.appendingPathComponent(dongLaoIndexFileName))
        }
        let lines = files.map { url -> String in
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            let modified = values?.contentModificationDate?.timeIntervalSince1970 ?? 0
            return "\(url.lastPathComponent)|\(values?.fileSize ?? -1)|\(modified)"
        }
        return Data(lines.joined(separator: "\n").utf8)
    }

    // MARK: - Dùng chung khi khôi phục

    /// Tên file đọc từ archive không được trỏ ra ngoài thư mục.
    static func isSafeFileName(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && !name.contains("/")
    }

    /// Trùng tên (không phân biệt hoa thường) thì thêm số: "Lan" ⇒ "Lan 2".
    static func uniqueName(_ name: String, taken: [String]) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = trimmed.isEmpty ? "Giọng" : trimmed
        var candidate = base
        var number = 2
        while taken.contains(where: { $0.caseInsensitiveCompare(candidate) == .orderedSame }) {
            candidate = "\(base) \(number)"
            number += 1
        }
        return candidate
    }
}
