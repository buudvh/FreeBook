import Foundation

/// Kho file của trình đọc **DongLao-TTS v1** (student GGUF q8_0 ~60,4 MB, 40 giọng preset,
/// 24 kHz — `dtts_sample_rate`, frame 1920 mẫu / 80 ms).
///
/// Bố cục: `Application Support/FreeBook/TTS/DongLao/student-q8_0.gguf` + `Voices/<id>.npy`
/// (tải lười từng giọng). Thư mục riêng như ViPocket / VieNeu để kho giọng NghiTTS không
/// nhận nhầm. Bộ phiên âm `sea_g2p.bin` **dùng chung** với VieNeu (`VieNeuModelStore`,
/// thư mục `Assets/`) — không tải bản thứ hai.
///
/// ## Nguồn tải — lệch tạm thời khỏi kho dữ liệu app
/// Như ViPocket: file chưa có trong kho `raikiri1498/TangCongCacData` nên tạm tải thẳng
/// kho gốc tại commit ghim, kiểm kích thước + SHA-256 (model) / header `.npy` (giọng)
/// trước khi nhận. Khi chép vào kho dữ liệu app thì đổi URL + ghim commit của kho đó.
enum DongLaoModelStore {
    /// `TTSManager.tool` của trình đọc này.
    static let tool = "donglao"
    /// Giọng mặc định khi chưa chọn / id đã lưu không còn trong catalog.
    static let defaultVoiceID = "lan-anh"
    /// Tần số mẫu của model; engine vẫn hỏi `dtts_sample_rate` lúc nạp và log nếu lệch.
    static let sampleRate = 24_000
    /// Chiều embedding một frame giọng (`dtts_voice_dim`).
    static let voiceDim = 64

    static let modelFileName = "student-q8_0.gguf"
    /// Bản f16 của 1.3.1382 (81.035.584 byte): máy đã tải thì `isInstalled` không nhận
    /// nữa, tải q8_0 xong `removeLegacyModel()` xoá file này.
    static let legacyModelFileNames = ["student-f16.gguf"]
    /// Kích thước đúng của file q8_0 ở commit ghim (63.340.864 byte = 60,4 MiB).
    static let modelByteCount: Int64 = 63_340_864
    static let modelSHA256 = "dc22ff332fc3a5dee5b451eb4a55c0fc7b074bd1cea3549dae7c210d86c32497"
    /// Commit ghim của kho gốc `DongLao/DongLao-TTS-v1-q8_0-gguf` trên Hugging Face
    /// (đối chiếu HF API 2026-12-19: LFS sha256/size khớp file local).
    static let modelRevision = "baa5c6557ab1810d35b0e7ab06537e7d6e392b42"
    /// Commit ghim của repo giọng preset `DongLaoAI/donglao-tts` trên GitHub.
    static let voicesRevision = "e83aaef"

    static var modelDownloadURL: URL? {
        URL(string: "https://huggingface.co/DongLao/DongLao-TTS-v1-q8_0-gguf/resolve/\(modelRevision)/\(modelFileName)")
    }

    static func voiceDownloadURL(voiceID: String) -> URL? {
        guard DongLaoVoiceCatalog.voice(id: voiceID) != nil else { return nil }
        return URL(string: "https://raw.githubusercontent.com/DongLaoAI/donglao-tts/\(voicesRevision)/src/donglaotts/voices/\(voiceID).npy")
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
        try voicesDirectoryURL().appendingPathComponent("\(voiceID).npy")
    }

    /// `sea_g2p.bin` dùng chung với VieNeu — đúng chỗ `VieNeuModelStore` cất.
    static func g2pURL() throws -> URL {
        try VieNeuModelStore().url(for: "sea_g2p.bin")
    }

    /// Đủ file lõi để đọc chưa: model đúng kích thước + `sea_g2p.bin` có mặt.
    /// Giọng preset tải lười riêng (`isVoiceInstalled`) nên không tính ở đây.
    /// Chỉ kiểm file ⇒ gọi được từ main.
    static var isInstalled: Bool {
        guard let model = try? modelURL(), let g2p = try? g2pURL() else { return false }
        let size = (try? model.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
        return Int64(size) == modelByteCount
            && FileManager.default.fileExists(atPath: g2p.path)
    }

    /// File giọng đã tải và qua kiểm header `.npy` tối thiểu chưa (xem `DongLaoVoiceCatalog`).
    static func isVoiceInstalled(voiceID: String) -> Bool {
        guard let url = try? voiceURL(voiceID: voiceID),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return false }
        return DongLaoVoiceCatalog.parseVoiceEmbedding(data) != nil
    }

    /// Dung lượng sẽ tải thêm cho gói lõi (model + `sea_g2p.bin` nếu chưa có) — nhãn nút
    /// tải nói trước. Giọng preset không tính: mỗi giọng vài chục KB và tải lười riêng.
    static var missingByteCount: Int64 {
        var total: Int64 = 0
        if let model = try? modelURL() {
            let size = (try? model.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            if Int64(size) != modelByteCount { total += modelByteCount }
        } else {
            total += modelByteCount
        }
        if let g2p = try? g2pURL(),
           !FileManager.default.fileExists(atPath: g2p.path) {
            total += VieNeuModelStore.fileByteCounts["sea_g2p.bin"] ?? 0
        }
        return total
    }

    /// Xoá model DongLao (cả bản f16 cũ nếu còn) + mọi giọng preset đã tải + gói/cache/
    /// marker decoder Core ML. **Không** xoá `sea_g2p.bin` — VieNeu / ViPocket còn dùng chung.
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

    /// Dọn file f16 cũ sau khi bản q8_0 đã tải + kiểm SHA-256 xong. Xoá hỏng không
    /// chặn việc đọc (chỉ tốn dung lượng) nên nuốt lỗi, ghi log — khuôn ViPocket.
    static func removeLegacyModel() {
        for name in legacyModelFileNames {
            guard let url = try? directoryURL().appendingPathComponent(name),
                  FileManager.default.fileExists(atPath: url.path) else { continue }
            do {
                try FileManager.default.removeItem(at: url)
                AppLogger.shared.log("🧹 [DongLao] Đã xoá model cũ \(name) sau khi tải q8_0")
            } catch {
                AppLogger.shared.log("❌ [DongLao] Xoá model cũ \(name) hỏng: \(error.localizedDescription)")
            }
        }
    }
}
