import Foundation

/// Kho file của trình đọc **ViPocket-TTS v2** (Matcha-TTS + Vocos, hai giọng song ngữ
/// Việt–Anh trong một model fp16 44,7 MB, 24 kHz; nâng cấp từ v1 MB-iSTFT-VITS một giọng
/// fp32 — anh Bửu duyệt 2026-12-22 sau mẫu nghe thử).
///
/// Bố cục: `Application Support/FreeBook/TTS/ViPocket/vipocket_tts_v2_fp16.onnx`.
/// Tách thư mục riêng như VieNeu để `ModelStore.getLocalVoiceIDs()` của Piper không nhận nhầm file
/// `.onnx` này thành một giọng NghiTTS. Bộ phiên âm `sea_g2p.bin` **dùng chung** với VieNeu
/// (`VieNeuModelStore`, thư mục `Assets/`) — không tải bản thứ hai 62,8 MB.
///
/// ## Nguồn tải — kho dữ liệu app
/// Quy ước 1.3.1256 + rule json 2026-12-21: URL/revision/SHA-256/kích thước nằm ở
/// `Sources/Resources/data-urls.json` (nhóm `tts.vipocket`), code đọc qua `AppDataManifest`.
/// Model gốc `mahpaoh/ViPocket-TTS-v2` revision `e8e6cc84`, chép vào `tts/vipocket/` của kho
/// `raikiri1498/TangCongCacData`. File v1 fp32/fp16/int8 cũ xoá sau khi v2 tải + kiểm SHA xong.
enum ViPocketModelStore {
    /// `TTSManager.tool` của trình đọc này.
    static let tool = "vipocket"
    static let sampleRate = 24_000

    /// Một giọng của model v2: `sid` đưa vào model + `length_scale` mặc định của tác giả
    /// (tốc độ người dùng chia vào length này, không thay thế nó).
    struct Voice: Identifiable, Sendable {
        let id: String
        let name: String
        let detail: String
        let speakerID: Int64
        let defaultLengthScale: Double
    }

    static let voices: [Voice] = [
        Voice(
            id: "ngoc-huyen", name: "Ngọc Huyền", detail: "Nữ · Việt + Anh",
            speakerID: 0, defaultLengthScale: 1.0
        ),
        Voice(
            id: "thien-tam-duc", name: "Thiền Tâm Đức", detail: "Nam · Việt + Anh",
            speakerID: 1, defaultLengthScale: 0.85
        )
    ]

    static let defaultVoice = voices[0]

    /// Hợp lệ hoá id giọng đã lưu: id v2 giữ nguyên; id v1 (`vipocket-v1`) và id lạ/rỗng
    /// về giọng mặc định Ngọc Huyền — chuyển đổi v1 ⇒ v2 không mất lựa chọn/cài đặt.
    static func resolvedVoice(id: String?) -> Voice {
        voices.first { $0.id == id } ?? defaultVoice
    }

    /// Giọng đã lưu của trình đọc (khoá `vipocketVoice`, chung trình đọc chính + dự phòng).
    static var storedVoice: Voice {
        resolvedVoice(id: UserDefaults.standard.string(forKey: "vipocketVoice"))
    }

    static let modelFileName = "vipocket_tts_v2_fp16.onnx"
    /// Bản cũ: v1 fp32 (tới 1.3.1407), fp16 của 1.3.1378, int8 của 1.3.1377;
    /// file cũ xoá sau khi tải v2 xong.
    static let legacyModelFileNames = [
        "vipocket_tts_v1_fp32.onnx",
        "vipocket_tts_v1_fp16.onnx",
        "vipocket_tts_v1_int8_fp16.onnx"
    ]
    /// Kích thước + SHA-256 ghim trong `data-urls.json` (rule 2026-12-21).
    static var modelByteCount: Int64 {
        AppDataManifest.fileInt64(["tts", "vipocket"], named: modelFileName, key: "sizeBytes") ?? 0
    }
    static var modelSHA256: String {
        AppDataManifest.fileString(["tts", "vipocket"], named: modelFileName, key: "sha256") ?? ""
    }
    /// Commit ghim của kho dữ liệu app `raikiri1498/TangCongCacData` (trong `data-urls.json`).
    static var dataRevision: String { AppDataManifest.revision(["tts", "vipocket"]) }

    static var modelDownloadURL: URL? {
        AppDataManifest.fileString(["tts", "vipocket"], named: modelFileName, key: "url")
            .flatMap(URL.init(string:))
            ?? AppDataRepository.url(path: "tts/vipocket/\(modelFileName)", revision: dataRevision)
    }

    /// Thư mục `FreeBook/TTS/ViPocket/` — tạo nếu chưa có.
    static func directoryURL(fileManager: FileManager = .default) throws -> URL {
        let appSupport = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = appSupport
            .appendingPathComponent("FreeBook/TTS/ViPocket", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func modelURL() throws -> URL {
        try directoryURL().appendingPathComponent(modelFileName)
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

    /// Model v2 trên đĩa **đúng kích thước ghim** chưa. File sai kích thước (tải dở, chép hỏng) coi như
    /// chưa có ⇒ đường tải tải lại thay vì kẹt "đã có file" mà không đọc được.
    static var isModelFileValid: Bool { byteCount(of: try? modelURL()) == modelByteCount }

    /// `sea_g2p.bin` trên đĩa đúng kích thước ghim chưa (cùng luật sai-kích-thước-thì-tải-lại).
    static var isG2PFileValid: Bool { byteCount(of: try? g2pURL()) == g2pByteCount }

    /// Cần tải model / `sea_g2p.bin` không — predicate chung cho nhãn dung lượng lẫn lượt tải thật.
    static var needsModelDownload: Bool { !isModelFileValid }
    static var needsG2PDownload: Bool { !isG2PFileValid }

    /// Đủ file để đọc chưa: model + `sea_g2p.bin` đều đúng kích thước. Chỉ kiểm file ⇒ gọi được từ main.
    static var isInstalled: Bool { isModelFileValid && isG2PFileValid }

    /// Dung lượng sẽ tải thêm (model + `sea_g2p.bin` nếu thiếu / sai kích thước) — nhãn nút tải nói trước.
    static var missingByteCount: Int64 {
        (needsModelDownload ? modelByteCount : 0) + (needsG2PDownload ? g2pByteCount : 0)
    }

    /// Xoá model ViPocket (cả bản v1 cũ nếu còn). **Không** xoá `sea_g2p.bin` — VieNeu còn dùng chung.
    static func deleteModel() throws {
        for name in [modelFileName] + legacyModelFileNames {
            let url = try directoryURL().appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
        }
    }

    /// Dọn file v1 cũ sau khi bản v2 đã tải + kiểm SHA-256 xong. Xoá hỏng không
    /// chặn việc đọc (chỉ tốn dung lượng) nên nuốt lỗi, ghi log.
    static func removeLegacyModel() {
        for name in legacyModelFileNames {
            guard let url = try? directoryURL().appendingPathComponent(name),
                  FileManager.default.fileExists(atPath: url.path) else { continue }
            do {
                try FileManager.default.removeItem(at: url)
                AppLogger.shared.log("🧹 [ViPocket] Đã xoá model cũ \(name) sau khi tải v2")
            } catch {
                AppLogger.shared.log("❌ [ViPocket] Xoá model cũ \(name) hỏng: \(error.localizedDescription)")
            }
        }
    }
}
