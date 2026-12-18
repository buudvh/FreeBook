import Foundation

/// Kho file của trình đọc **DongLao-TTS v1** (student GGUF f16 ~77,3 MB, 40 giọng preset,
/// 24 kHz — `dtts_sample_rate`, frame 1920 mẫu / 80 ms).
///
/// Bố cục: `Application Support/FreeBook/TTS/DongLao/student-f16.gguf` + `Voices/<id>.npy`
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

    static let modelFileName = "student-f16.gguf"
    /// Kích thước đúng của file f16 ở commit ghim.
    static let modelByteCount: Int64 = 81_035_584
    static let modelSHA256 = "c90f1b21cc49ce8622fcc01000d8c4740ab64ab3f16e8751aefe4be00fde8c40"
    /// Commit ghim của kho gốc `DongLao/DongLao-TTS-v1-f16-gguf` trên Hugging Face.
    static let modelRevision = "6aefe8bb0d1ef8cabccfe9b9a6fb06bda3e862cf"
    /// Commit ghim của repo giọng preset `DongLaoAI/donglao-tts` trên GitHub.
    static let voicesRevision = "e83aaef"

    static var modelDownloadURL: URL? {
        URL(string: "https://huggingface.co/DongLao/DongLao-TTS-v1-f16-gguf/resolve/\(modelRevision)/\(modelFileName)")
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
        if let model = try? modelURL(),
           !FileManager.default.fileExists(atPath: model.path) {
            total += modelByteCount
        }
        if let g2p = try? g2pURL(),
           !FileManager.default.fileExists(atPath: g2p.path) {
            total += VieNeuModelStore.fileByteCounts["sea_g2p.bin"] ?? 0
        }
        return total
    }

    /// Xoá model DongLao + mọi giọng preset đã tải. **Không** xoá `sea_g2p.bin` —
    /// VieNeu / ViPocket còn dùng chung.
    static func deleteModel() throws {
        let fileManager = FileManager.default
        let model = try modelURL()
        if fileManager.fileExists(atPath: model.path) {
            try fileManager.removeItem(at: model)
        }
        let voices = try voicesDirectoryURL()
        if fileManager.fileExists(atPath: voices.path) {
            try fileManager.removeItem(at: voices)
        }
    }
}
