import CryptoKit
import Foundation

/// Tải gói DongLao: model GGUF q8_0 (60,4 MB, kho gốc Hugging Face tại commit ghim — xem
/// ghi chú lệch kho dữ liệu ở `DongLaoModelStore`) + `sea_g2p.bin` dùng chung nếu chưa có
/// (lấy đúng nguồn ghim của VieNeu qua `VieNeuTurboModelClient.downloadG2PDictionary`,
/// không khai nguồn thứ hai) + giọng preset mặc định. Giọng khác tải lười từng giọng qua
/// `downloadVoice` khi người dùng chọn / nghe thử. Đường truyền file dùng chung
/// `VieNeuTurboModelClient.transfer` (tiến độ theo byte, ghi `.partial` rồi đổi tên,
/// kiểm kích thước).
///
/// Model tải xong kiểm **SHA-256**; giọng tải xong kiểm header `.npy`
/// (`DongLaoVoiceCatalog.parseVoiceEmbedding`). Lệch ⇒ xoá file và báo lỗi, không để
/// engine nạp file hỏng.
enum DongLaoModelClient {
    enum Failure: LocalizedError {
        case badURL(String)
        case checksumMismatch
        case invalidVoice(String)

        var errorDescription: String? {
            switch self {
            case .badURL(let what):
                return "Địa chỉ tải \(what) không hợp lệ."
            case .checksumMismatch:
                return "File model DongLao tải về không khớp SHA-256 đã ghim — đã xoá, hãy tải lại."
            case .invalidVoice(let voiceID):
                return "File giọng DongLao \"\(voiceID)\" tải về không đúng định dạng — đã xoá, hãy tải lại."
            }
        }
    }

    typealias ByteProgress = @Sendable (Int64, Int64) -> Void

    /// Tải những gì còn thiếu của gói lõi + giọng `voiceID` (mặc định `lan-anh`, để cài
    /// xong là đọc được ngay). `report(completed, total)` theo byte của cả lượt; giọng
    /// preset vài chục KB nên không tính vào tổng, chỉ tải kèm ở cuối.
    static func prefetch(
        voiceID: String = DongLaoModelStore.defaultVoiceID,
        report: @escaping ByteProgress
    ) async throws {
        let modelURL = try DongLaoModelStore.modelURL()
        let g2pURL = try DongLaoModelStore.g2pURL()
        // Máy đã tải f16 (1.3.1382) chưa có file q8_0 ⇒ tải lại; file q8_0 / `sea_g2p.bin`
        // sai kích thước (tải dở / hỏng) cũng tải lại (predicate chung với nhãn dung lượng).
        let needsModel = DongLaoModelStore.needsModelDownload
        let needsG2P = DongLaoModelStore.needsG2PDownload
        let g2pBytes = DongLaoModelStore.g2pByteCount
        let total = (needsModel ? DongLaoModelStore.modelByteCount : 0)
            + (needsG2P ? g2pBytes : 0)
        var completed: Int64 = 0
        report(0, total)

        if needsG2P {
            try Task.checkCancellation()
            let base = completed
            try await VieNeuTurboModelClient.downloadG2PDictionary(to: g2pURL) { done, _ in
                report(base + done, total)
            }
            completed += g2pBytes
            report(completed, total)
        }
        if needsModel {
            try Task.checkCancellation()
            guard let url = DongLaoModelStore.modelDownloadURL else {
                throw Failure.badURL("model DongLao")
            }
            let base = completed
            try await VieNeuTurboModelClient.transfer(
                session: .shared,
                from: url,
                to: modelURL,
                name: DongLaoModelStore.modelFileName,
                expectedBytes: DongLaoModelStore.modelByteCount
            ) { done, _ in
                report(base + done, total)
            }
            try verifyChecksum(of: modelURL)
            completed += DongLaoModelStore.modelByteCount
            report(completed, total)
        }
        // q8_0 đã đủ (vừa tải + kiểm SHA-256, hoặc đã có sẵn đúng kích thước) ⇒ dọn f16 cũ.
        DongLaoModelStore.removeLegacyModel()
        try await downloadVoice(voiceID: voiceID)
        AppLogger.shared.log("⬇️ [DongLao] Gói model đủ (GGUF q8_0 + sea_g2p.bin + giọng \(voiceID))")
    }

    /// Tải lười một giọng preset nếu chưa có / file hỏng. Idempotent; gọi được ngoài main.
    /// Huỷ được qua `Task` gọi (đường `transfer` dùng `URLSession` async).
    static func downloadVoice(voiceID: String) async throws {
        let resolved = DongLaoVoiceCatalog.resolvedVoiceID(voiceID)
        guard !DongLaoModelStore.isVoiceInstalled(voiceID: resolved) else { return }
        // Giọng clone không có nguồn tải: file mất/hỏng là lỗi thật, không tải preset thay.
        if DongLaoClonedVoiceStore.isClonedVoiceID(resolved) {
            throw Failure.invalidVoice(resolved)
        }
        try Task.checkCancellation()
        guard let url = DongLaoModelStore.voiceDownloadURL(voiceID: resolved) else {
            throw Failure.badURL("giọng DongLao \"\(resolved)\"")
        }
        let destination = try DongLaoModelStore.voiceURL(voiceID: resolved)
        try await VieNeuTurboModelClient.transfer(
            session: .shared,
            from: url,
            to: destination,
            name: "\(resolved).npy",
            expectedBytes: nil,
            progress: nil
        )
        guard DongLaoModelStore.isVoiceInstalled(voiceID: resolved) else {
            try? FileManager.default.removeItem(at: destination)
            AppLogger.shared.log("❌ [DongLao] File giọng \(resolved) không qua kiểm .npy — đã xoá")
            throw Failure.invalidVoice(resolved)
        }
        AppLogger.shared.log("⬇️ [DongLao] Đã tải giọng \(resolved)")
    }

    private static func verifyChecksum(of url: URL) throws {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        guard digest == DongLaoModelStore.modelSHA256 else {
            try? FileManager.default.removeItem(at: url)
            AppLogger.shared.log("❌ [DongLao] SHA-256 model lệch: \(digest)")
            throw Failure.checksumMismatch
        }
    }
}
