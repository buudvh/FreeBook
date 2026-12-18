import Foundation

/// Kho file của trình đọc **ViPocket-TTS v1** (MB-iSTFT-VITS ~10,4M tham số, một giọng cố định, 24 kHz).
///
/// Bố cục: `Application Support/FreeBook/TTS/ViPocket/vipocket_tts_v1_fp32.onnx` (41.953.251 byte).
/// Tách thư mục riêng như VieNeu để `ModelStore.getLocalVoiceIDs()` của Piper không nhận nhầm file
/// `.onnx` này thành một giọng NghiTTS. Bộ phiên âm `sea_g2p.bin` **dùng chung** với VieNeu
/// (`VieNeuModelStore`, thư mục `Assets/`) — không tải bản thứ hai 62,8 MB.
///
/// ## Nguồn tải — lệch tạm thời khỏi kho dữ liệu app
/// Quy ước 1.3.1256: dữ liệu tải về nằm ở kho `raikiri1498/TangCongCacData`. File ViPocket **chưa có**
/// trong kho đó và lượt tích hợp này không có quyền ghi vào kho, nên tạm tải thẳng từ kho gốc
/// `mahpaoh/ViPocket-TTS-v1` tại commit ghim dưới đây, kiểm kích thước + SHA-256 trước khi nhận.
/// Khi anh Bửu chép file vào `tts/vipocket/` của kho dữ liệu app thì đổi `modelURL` sang
/// `AppDataRepository.url(path:revision:)` và ghim commit của kho đó.
enum ViPocketModelStore {
    /// `TTSManager.tool` của trình đọc này.
    static let tool = "vipocket"
    /// Giọng duy nhất của model — giá trị `selectedVoice` / khoá giọng dự phòng.
    static let voiceID = "vipocket-v1"
    static let voiceName = "ViPocket"
    static let sampleRate = 24_000

    static let modelFileName = "vipocket_tts_v1_fp32.onnx"
    /// Bản cũ: int8 của 1.3.1377 (anh Bửu nghe hơi dở) và fp16 của 1.3.1378 (ổn hơn int8 nhưng
    /// 1,5× vẫn mất chữ nên thử fp32 ở 1.3.1379); file cũ xoá sau khi tải bản mới.
    static let legacyModelFileNames = ["vipocket_tts_v1_fp16.onnx", "vipocket_tts_v1_int8_fp16.onnx"]
    /// Kích thước đúng của file fp32 ở commit ghim (đo trên file thật + đối chiếu LFS oid của kho gốc 2026-12-18).
    static let modelByteCount: Int64 = 41_953_251
    static let modelSHA256 = "9bb64de48c9d41fbe2fbae5d1b052c0899480930e0497bd5710f362bdb052225"
    /// Commit ghim của kho gốc `mahpaoh/ViPocket-TTS-v1` (2026-12-18).
    static let upstreamRevision = "5f68276df9a9e552b12f21535feab70de358e1c0"

    static var modelDownloadURL: URL? {
        URL(string: "https://huggingface.co/mahpaoh/ViPocket-TTS-v1/resolve/\(upstreamRevision)/onnx/\(modelFileName)")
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

    /// Đủ file để đọc chưa: model đúng kích thước + `sea_g2p.bin` có mặt. Chỉ kiểm file ⇒ gọi được từ main.
    static var isInstalled: Bool {
        guard let model = try? modelURL(), let g2p = try? g2pURL() else { return false }
        let size = (try? model.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
        return Int64(size) == modelByteCount
            && FileManager.default.fileExists(atPath: g2p.path)
    }

    /// Dung lượng sẽ tải thêm (model + `sea_g2p.bin` nếu chưa có) — nhãn nút tải nói trước.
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

    /// Xoá model ViPocket (cả bản fp16/int8 cũ nếu còn). **Không** xoá `sea_g2p.bin` — VieNeu còn dùng chung.
    static func deleteModel() throws {
        for name in [modelFileName] + legacyModelFileNames {
            let url = try directoryURL().appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
        }
    }

    /// Dọn file fp16/int8 cũ sau khi bản fp32 đã tải + kiểm SHA-256 xong. Xoá hỏng không
    /// chặn việc đọc (chỉ tốn dung lượng) nên nuốt lỗi, ghi log.
    static func removeLegacyModel() {
        for name in legacyModelFileNames {
            guard let url = try? directoryURL().appendingPathComponent(name),
                  FileManager.default.fileExists(atPath: url.path) else { continue }
            do {
                try FileManager.default.removeItem(at: url)
                AppLogger.shared.log("🧹 [ViPocket] Đã xoá model cũ \(name) sau khi tải fp32")
            } catch {
                AppLogger.shared.log("❌ [ViPocket] Xoá model cũ \(name) hỏng: \(error.localizedDescription)")
            }
        }
    }
}
