import Foundation

/// Kho file của trình đọc **VietTiny-TTS v0.6.1** (24 giọng song ngữ Việt–Anh, model int8 +
/// rhythm + letters ONNX, 24 kHz). Cả gói là **một zip duy nhất** `viettiny-v0.6.1.zip`
/// (~7,0 MB) trong kho dữ liệu app `tts/viettiny/` của `TangCongCacData`; URL/revision/
/// SHA-256/kích thước ở `Sources/Resources/data-urls.json` nhóm `tts.viettiny`, code đọc qua
/// `AppDataManifest` (rule 2026-12-21 — không ghi URL/SHA trong code).
///
/// Bố cục sau giải nén: `Application Support/FreeBook/TTS/VietTiny/viettiny/…`
/// (`viettiny_int8.onnx`, `viettiny_rhythm.onnx`, `vocab.json`, `lexicon.txt.gz`,
/// `letters.onnx`, `voices/<id>.bin` 24 file, `voices/en/<id>.bin` 24 file). Thư mục riêng
/// như ViPocket để `ModelStore.getLocalVoiceIDs()` của Piper không nhận nhầm `.onnx`.
/// Predicate `isInstalled` kiểm **đủ file + đúng kích thước từng file chính** — file sai
/// kích thước (giải nén dở, chép hỏng) coi như chưa có ⇒ đường tải tải lại cả zip.
enum VietTinyModelStore {
    /// `TTSManager.tool` của trình đọc này.
    static let tool = "viettiny"
    static let sampleRate = 24_000
    /// Chiều vector giọng (`voices/<id>.bin` = 352 float32); bản Anh `voices/en/<id>.bin`
    /// = 96 float32 thay 96 phần tử đầu khi câu tiếng Anh (nhịp Anh, âm sắc giữ nguyên).
    static let voiceDimension = 352
    static let englishStyleDimension = 96

    /// Một giọng trong gói: `id` là tên file `voices/<id>.bin`, `detail` là giới tính · miền.
    struct Voice: Identifiable, Sendable {
        let id: String
        let name: String
        let detail: String
    }

    static let voices: [Voice] = [
        Voice(id: "truc_ly", name: "Trúc Ly", detail: "Nữ · Bắc"),
        Voice(id: "ngoc_huyen", name: "Ngọc Huyền", detail: "Nữ · Bắc"),
        Voice(id: "hai_dang", name: "Hải Đăng", detail: "Nam · Bắc"),
        Voice(id: "adam_bua", name: "Adam Bựa", detail: "Nam · Bắc"),
        Voice(id: "thien_minh", name: "Thiện Minh", detail: "Nam · Bắc"),
        Voice(id: "mai_anh", name: "Mai Anh", detail: "Nữ · Bắc"),
        Voice(id: "thien_tam_duc", name: "Thiền Tâm Đức", detail: "Nam · Bắc"),
        Voice(id: "minh_duc", name: "Minh Đức", detail: "Nam · Bắc"),
        Voice(id: "pham_tuyen", name: "Phạm Tuyên", detail: "Nam · Bắc"),
        Voice(id: "xuan_vinh", name: "Xuân Vĩnh", detail: "Nam · Bắc"),
        Voice(id: "thanh_binh", name: "Thanh Bình", detail: "Nam · Bắc"),
        Voice(id: "ngoc_linh", name: "Ngọc Linh", detail: "Nữ · Bắc"),
        Voice(id: "doan_trang", name: "Đoan Trang", detail: "Nữ · Bắc"),
        Voice(id: "quynh_anh", name: "Quỳnh Anh", detail: "Nữ · Bắc"),
        Voice(id: "quoc_tuan", name: "Quốc Tuấn", detail: "Nam · Bắc"),
        Voice(id: "quang_son", name: "Quang Sơn", detail: "Nam · Trung"),
        Voice(id: "ngoc_tran", name: "Ngọc Trân", detail: "Nữ · Trung"),
        Voice(id: "thai_son", name: "Thái Sơn", detail: "Nam · Nam"),
        Voice(id: "thuc_doan", name: "Thục Đoan", detail: "Nữ · Nam"),
        Voice(id: "thuy_dung", name: "Thùy Dung", detail: "Nữ · Nam"),
        Voice(id: "minh_triet", name: "Minh Triết", detail: "Nam · Nam"),
        Voice(id: "my_duyen", name: "Mỹ Duyên", detail: "Nữ · Nam"),
        Voice(id: "duc_tri", name: "Đức Trí", detail: "Nam · Nam"),
        Voice(id: "kim_thanh", name: "Kim Thanh", detail: "Nữ · Nam")
    ]

    static let defaultVoice = voices[0]

    /// Hợp lệ hoá id giọng đã lưu: id lạ/rỗng về giọng mặc định Trúc Ly.
    static func resolvedVoice(id: String?) -> Voice {
        voices.first { $0.id == id } ?? defaultVoice
    }

    /// Giọng đã lưu của trình đọc (khoá `viettinyVoice`, chung trình đọc chính + dự phòng).
    static var storedVoice: Voice {
        resolvedVoice(id: UserDefaults.standard.string(forKey: "viettinyVoice"))
    }

    // MARK: - Gói zip trong data-urls.json

    static let archiveFileName = "viettiny-v0.6.1.zip"
    /// Kích thước + SHA-256 ghim trong `data-urls.json` (rule 2026-12-21).
    static var archiveByteCount: Int64 {
        AppDataManifest.fileInt64(["tts", "viettiny"], named: archiveFileName, key: "sizeBytes") ?? 0
    }
    static var archiveSHA256: String {
        AppDataManifest.fileString(["tts", "viettiny"], named: archiveFileName, key: "sha256") ?? ""
    }
    /// Commit ghim của kho dữ liệu app `raikiri1498/TangCongCacData` (trong `data-urls.json`).
    static var dataRevision: String { AppDataManifest.revision(["tts", "viettiny"]) }

    static var archiveDownloadURL: URL? {
        AppDataManifest.fileString(["tts", "viettiny"], named: archiveFileName, key: "url")
            .flatMap(URL.init(string:))
            ?? AppDataRepository.url(path: "tts/viettiny/\(archiveFileName)", revision: dataRevision)
    }

    // MARK: - Đường dẫn trên đĩa

    /// Thư mục `FreeBook/TTS/VietTiny/` — tạo nếu chưa có. Xoá model xoá cả thư mục này.
    static func directoryURL(fileManager: FileManager = .default) throws -> URL {
        let appSupport = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = appSupport
            .appendingPathComponent("FreeBook/TTS/VietTiny", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// Thư mục gốc của gói sau giải nén (`…/VietTiny/viettiny/`).
    static func packageURL() throws -> URL {
        try directoryURL().appendingPathComponent("viettiny", isDirectory: true)
    }

    static func fileURL(_ relativePath: String) throws -> URL {
        try packageURL().appendingPathComponent(relativePath)
    }

    static func voiceURL(id: String, englishStyle: Bool) throws -> URL {
        try fileURL(englishStyle ? "voices/en/\(id).bin" : "voices/\(id).bin")
    }

    /// File chính + kích thước đúng của gói v0.6.1 (byte, đo từ gói gốc). Predicate
    /// `isInstalled` so từng file; lệch một file là tải lại cả zip.
    static let expectedFileSizes: [(path: String, bytes: Int64)] = [
        ("viettiny_int8.onnx", 4_967_316),
        ("viettiny_rhythm.onnx", 1_162_287),
        ("vocab.json", 1_245),
        ("lexicon.txt.gz", 820_786),
        ("letters.onnx", 753_282)
    ] + voices.flatMap { voice in
        [
            (path: "voices/\(voice.id).bin", bytes: Int64(voiceDimension * 4)),
            (path: "voices/en/\(voice.id).bin", bytes: Int64(englishStyleDimension * 4))
        ]
    }

    private static func byteCount(of url: URL?) -> Int64 {
        guard let url else { return -1 }
        return Int64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? -1)
    }

    /// Đủ file để đọc chưa: mọi file chính + 48 file giọng đúng kích thước. Chỉ kiểm
    /// file ⇒ gọi được từ main.
    static var isInstalled: Bool {
        expectedFileSizes.allSatisfy { byteCount(of: try? fileURL($0.path)) == $0.bytes }
    }

    /// Cần tải (lại) gói không — predicate chung cho nhãn dung lượng lẫn lượt tải thật.
    static var needsDownload: Bool { !isInstalled }

    /// Dung lượng sẽ tải thêm (cả zip khi thiếu/sai bất kỳ file nào) — nhãn nút tải nói trước.
    static var missingByteCount: Int64 { needsDownload ? archiveByteCount : 0 }

    /// Xoá model VietTiny: cả thư mục `VietTiny/` (gói giải nén + zip tạm nếu còn).
    /// Người gọi phải nhả runtime trước (`VietTinyTTSService.releaseRuntimeAndWait()`).
    static func deleteModel() throws {
        let directory = try directoryURL()
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }
}
