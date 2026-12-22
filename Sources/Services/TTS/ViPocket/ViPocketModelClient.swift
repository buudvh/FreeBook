import CryptoKit
import Foundation

/// Tải gói ViPocket: model v2 fp16 (44,7 MB, kho dữ liệu app `tts/vipocket/` tại commit ghim — xem
/// `ViPocketModelStore`) + `sea_g2p.bin` dùng chung nếu chưa có (lấy
/// đúng nguồn ghim của VieNeu qua `VieNeuTurboModelClient.downloadG2PDictionary`, không khai nguồn
/// thứ hai). Đường truyền file dùng chung `VieNeuTurboModelClient.transfer` (tiến độ theo byte,
/// ghi `.partial` rồi đổi tên, kiểm kích thước).
///
/// Model tải xong kiểm **SHA-256**; lệch ⇒ xoá file và báo lỗi, không để engine nạp file hỏng.
enum ViPocketModelClient {
    enum Failure: LocalizedError {
        case badURL
        case checksumMismatch

        var errorDescription: String? {
            switch self {
            case .badURL:
                return "Địa chỉ tải model ViPocket không hợp lệ."
            case .checksumMismatch:
                return "File model ViPocket tải về không khớp SHA-256 đã ghim — đã xoá, hãy tải lại."
            }
        }
    }

    typealias ByteProgress = @Sendable (Int64, Int64) -> Void

    /// Tải những gì còn thiếu. `report(completed, total)` theo byte của cả lượt.
    static func prefetch(report: @escaping ByteProgress) async throws {
        let modelURL = try ViPocketModelStore.modelURL()
        let g2pURL = try ViPocketModelStore.g2pURL()
        // Sai kích thước cũng tải lại (predicate chung với nhãn dung lượng) — file tải dở không kẹt.
        let needsModel = ViPocketModelStore.needsModelDownload
        let needsG2P = ViPocketModelStore.needsG2PDownload
        let g2pBytes = ViPocketModelStore.g2pByteCount
        let total = (needsModel ? ViPocketModelStore.modelByteCount : 0)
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
            guard let url = ViPocketModelStore.modelDownloadURL else {
                throw Failure.badURL
            }
            let base = completed
            try await VieNeuTurboModelClient.transfer(
                session: .shared,
                from: url,
                to: modelURL,
                name: ViPocketModelStore.modelFileName,
                expectedBytes: ViPocketModelStore.modelByteCount
            ) { done, _ in
                report(base + done, total)
            }
            try verifyChecksum(of: modelURL)
            completed += ViPocketModelStore.modelByteCount
            report(completed, total)
        }
        ViPocketModelStore.removeLegacyModel()
        AppLogger.shared.log("⬇️ [ViPocket] Gói model đủ (model v2 fp16 + sea_g2p.bin)")
    }

    private static func verifyChecksum(of url: URL) throws {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        guard digest == ViPocketModelStore.modelSHA256 else {
            try? FileManager.default.removeItem(at: url)
            AppLogger.shared.log("❌ [ViPocket] SHA-256 model lệch: \(digest)")
            throw Failure.checksumMismatch
        }
    }
}
