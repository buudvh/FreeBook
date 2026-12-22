import Foundation

/// Kho file của trình đọc **DongLao-TTS v1** (student GGUF all-q8 ~42,4 MB, 40 giọng preset,
/// 24 kHz — `dtts_sample_rate`, frame 1920 mẫu / 80 ms).
///
/// Bố cục: `Application Support/FreeBook/TTS/DongLao/student-allq8.gguf` + `Voices/<id>.npy`
/// (tải lười từng giọng). Thư mục riêng như ViPocket / VieNeu để kho giọng NghiTTS không
/// nhận nhầm. Bộ phiên âm `sea_g2p.bin` **dùng chung** với VieNeu (`VieNeuModelStore`,
/// thư mục `Assets/`) — không tải bản thứ hai.
///
/// ## Nguồn tải — kho dữ liệu app
/// Model + giọng nằm ở `tts/donglao/` của kho `raikiri1498/TangCongCacData`
/// (`AppDataRepository`), ghim commit `dataRevision`, kiểm kích thước + SHA-256
/// (model) / header `.npy` (giọng) trước khi nhận.
enum DongLaoModelStore {
    /// `TTSManager.tool` của trình đọc này.
    static let tool = "donglao"
    /// Giọng mặc định khi chưa chọn / id đã lưu không còn trong catalog.
    static let defaultVoiceID = "lan-anh"
    /// Tần số mẫu của model; engine vẫn hỏi `dtts_sample_rate` lúc nạp và log nếu lệch.
    static let sampleRate = 24_000
    /// Chiều embedding một frame giọng (`dtts_voice_dim`).
    static let voiceDim = 64

    static let modelFileName = "student-allq8.gguf"
    /// Bản cũ: q8_0 một phần (backbone q8, flow/decoder f16, 63.340.864 byte) và
    /// f16 của 1.3.1382 (81.035.584 byte). Máy đã tải thì `isInstalled` không nhận
    /// nữa, tải all-q8 xong `removeLegacyModel()` xoá các file này.
    static let legacyModelFileNames = ["student-q8_0.gguf", "student-f16.gguf"]
    /// Kích thước/SHA-256 đúng của file all-q8 ở revision ghim trong `data-urls.json`
    /// (44.488.384 byte = 42,4 MiB) — đọc qua manifest, không khai hằng số trong code.
    static var modelByteCount: Int64 {
        AppDataManifest.fileInt64(["tts", "donglao"], named: modelFileName, key: "sizeBytes") ?? 0
    }
    static var modelSHA256: String {
        AppDataManifest.fileString(["tts", "donglao"], named: modelFileName, key: "sha256") ?? ""
    }
    /// Commit ghim của kho dữ liệu app chứa model + giọng + encoder + gói Core ML.
    static var dataRevision: String { AppDataManifest.revision(["tts", "donglao"]) }

    static var modelDownloadURL: URL? {
        // Model all-q8 có revision riêng trong mục file của data-urls.json; revision
        // nhóm vẫn ghim giọng/encoder/Core ML cũ để không bắt tải/biên dịch lại.
        if let url = AppDataManifest.fileString(
            ["tts", "donglao"], named: modelFileName, key: "url"
        ) {
            return URL(string: url)
        }
        let revision = AppDataManifest.fileString(
            ["tts", "donglao"], named: modelFileName, key: "revision"
        ) ?? dataRevision
        return AppDataRepository.url(path: "tts/donglao/\(modelFileName)", revision: revision)
    }

    static func voiceDownloadURL(voiceID: String) -> URL? {
        guard DongLaoVoiceCatalog.voice(id: voiceID) != nil else { return nil }
        return AppDataRepository.url(
            path: "tts/donglao/voices/\(voiceID).npy", revision: dataRevision
        )
    }

    /// Thư mục `FreeBook/TTS/DongLao/` — tạo nếu chưa có.
    static func directoryURL(fileManager: FileManager = .default) throws -> URL {
        let appSupport = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = appSupport
            .appendingPathComponent("FreeBook/TTS/DongLao", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func voicesDirectoryURL() throws -> URL {
        let directory = try directoryURL()
            .appendingPathComponent("Voices", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func modelURL() throws -> URL {
        try directoryURL().appendingPathComponent(modelFileName)
    }

    static func voiceURL(voiceID: String) throws -> URL {
        if DongLaoClonedVoiceStore.isClonedVoiceID(voiceID) {
            return try DongLaoClonedVoiceStore.voiceURL(voiceID: voiceID)
        }
        return try voicesDirectoryURL().appendingPathComponent("\(voiceID).npy")
    }

    /// `sea_g2p.bin` dùng chung với VieNeu — đúng chỗ `VieNeuModelStore` cất.
    static func g2pURL() throws -> URL {
        try VieNeuModelStore().url(for: "sea_g2p.bin")
    }

    /// Kích thước ghim của `sea_g2p.bin` dùng chung (bảng của VieNeu — một nguồn sự thật).
    static var g2pByteCount: Int64 { VieNeuModelStore.fileByteCounts["sea_g2p.bin"] ?? 0 }

    private static func byteCount(of url: URL?) -> Int64 {
        guard let url else { return -1 }
        return Int64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? -1)
    }

    /// Model all-q8 trên đĩa **đúng kích thước ghim** chưa (khuôn ViPocket).
    static var isModelFileValid: Bool { byteCount(of: try? modelURL()) == modelByteCount }

    /// `sea_g2p.bin` trên đĩa đúng kích thước ghim chưa — sai kích thước (tải dở / hỏng)
    /// coi như chưa có ⇒ đường tải tải lại thay vì kẹt "đã có file" mà không đọc được.
    static var isG2PFileValid: Bool { byteCount(of: try? g2pURL()) == g2pByteCount }

    /// Cần tải model / `sea_g2p.bin` không — predicate chung cho nhãn dung lượng lẫn lượt tải thật.
    static var needsModelDownload: Bool { !isModelFileValid }
    static var needsG2PDownload: Bool { !isG2PFileValid }

    /// Đủ file lõi để đọc chưa: model + `sea_g2p.bin` đều đúng kích thước.
    /// Giọng preset tải lười riêng (`isVoiceInstalled`) nên không tính ở đây.
    /// Chỉ kiểm file ⇒ gọi được từ main.
    static var isInstalled: Bool { isModelFileValid && isG2PFileValid }

    /// File giọng đã tải và qua kiểm header `.npy` tối thiểu chưa (xem `DongLaoVoiceCatalog`).
    static func isVoiceInstalled(voiceID: String) -> Bool {
        guard let url = try? voiceURL(voiceID: voiceID),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return false }
        return DongLaoVoiceCatalog.parseVoiceEmbedding(data) != nil
    }

    /// Dung lượng sẽ tải thêm cho gói lõi (model + `sea_g2p.bin` nếu chưa có) — nhãn nút
    /// tải nói trước. Giọng preset không tính: mỗi giọng vài chục KB và tải lười riêng.
    static var missingByteCount: Int64 {
        (needsModelDownload ? modelByteCount : 0) + (needsG2PDownload ? g2pByteCount : 0)
    }

    /// Xoá model DongLao (cả bản cũ nếu còn) + mọi giọng preset đã tải + gói/cache/
    /// marker decoder Core ML. **Không** xoá `sea_g2p.bin` (VieNeu / ViPocket còn dùng
    /// chung), giọng clone và gói encoder clone (dữ liệu người dùng / tải riêng).
    static func deleteModel() throws {
        DongLaoCoreMLRoute.releaseSession(reason: "xoá model DongLao")
        (try? DongLaoCoreMLPackage())?.deleteAll()
        let fileManager = FileManager.default
        for name in [modelFileName] + legacyModelFileNames {
            let url = try directoryURL().appendingPathComponent(name)
            if fileManager.fileExists(atPath: url.path) {
                try fileManager.removeItem(at: url)
            }
        }
        let voices = try voicesDirectoryURL()
        if fileManager.fileExists(atPath: voices.path) {
            try fileManager.removeItem(at: voices)
        }
    }

    /// Xoá file của **một** giọng preset đã tải (`Voices/<id>.npy`, 1.3.1395) — giữ model,
    /// `sea_g2p.bin`, giọng clone và gói encoder; tải lại bằng nút ⬇ của giọng. Id clone /
    /// id lạ bị bỏ qua (giọng clone xoá qua `DongLaoClonedVoiceStore`).
    static func deleteVoice(voiceID: String) throws {
        guard DongLaoVoiceCatalog.voices.contains(where: { $0.id == voiceID }) else { return }
        let url = try voicesDirectoryURL().appendingPathComponent("\(voiceID).npy")
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        AppLogger.shared.log("🗑️ [DongLao] Đã xoá file giọng preset \(voiceID)")
    }

    /// Dọn file model cũ sau khi bản all-q8 đã tải + kiểm SHA-256 xong. Xoá hỏng không
    /// chặn việc đọc (chỉ tốn dung lượng) nên nuốt lỗi, ghi log — khuôn ViPocket.
    static func removeLegacyModel() {
        for name in legacyModelFileNames {
            guard let url = try? directoryURL().appendingPathComponent(name),
                  FileManager.default.fileExists(atPath: url.path) else { continue }
            do {
                try FileManager.default.removeItem(at: url)
                AppLogger.shared.log("🧹 [DongLao] Đã xoá model cũ \(name) sau khi tải all-q8")
            } catch {
                AppLogger.shared.log("❌ [DongLao] Xoá model cũ \(name) hỏng: \(error.localizedDescription)")
            }
        }
    }
}
