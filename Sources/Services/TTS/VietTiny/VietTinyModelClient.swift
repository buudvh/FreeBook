import CryptoKit
import Foundation

/// Tải gói **VietTiny-TTS v0.6.1**: một zip duy nhất `viettiny-v0.6.1.zip` (~7,0 MB, kho dữ
/// liệu app `tts/viettiny/` tại commit ghim — xem `VietTinyModelStore`). Đường truyền file
/// dùng chung `VieNeuTurboModelClient.transfer` (tiến độ theo byte, ghi `.partial` rồi đổi
/// tên, kiểm kích thước) như ViPocket.
///
/// Zip tải xong kiểm **SHA-256 trước khi giải nén**; lệch ⇒ xoá zip và báo lỗi, không giải
/// nén file hỏng. Giải nén qua `BackupZipArchive.extract` (ZIPFoundation — file duy nhất
/// được phép gọi thư viện đó) vào thư mục tạm
/// trong `VietTiny/`, kiểm đủ file + đúng kích thước (`VietTinyModelStore.expectedFileSizes`)
/// rồi mới thay thư mục gói cũ — hỏng giữa chừng không phá gói đang đọc được.
enum VietTinyModelClient {
    enum Failure: LocalizedError {
        case badURL
        case checksumMismatch
        case incompletePackage

        var errorDescription: String? {
            switch self {
            case .badURL:
                return "Địa chỉ tải model VietTiny không hợp lệ."
            case .checksumMismatch:
                return "File model VietTiny tải về không khớp SHA-256 đã ghim — đã xoá, hãy tải lại."
            case .incompletePackage:
                return "Gói model VietTiny giải nén thiếu file — hãy tải lại."
            }
        }
    }

    typealias ByteProgress = @Sendable (Int64, Int64) -> Void

    /// Tải gói nếu còn thiếu/sai kích thước. `report(completed, total)` theo byte của zip.
    static func prefetch(report: @escaping ByteProgress) async throws {
        let total = VietTinyModelStore.missingByteCount
        report(0, total)
        guard VietTinyModelStore.needsDownload else {
            AppLogger.shared.log("⬇️ [VietTiny] Gói model đã đủ, không tải lại")
            return
        }
        guard let url = VietTinyModelStore.archiveDownloadURL else {
            throw Failure.badURL
        }
        let directory = try VietTinyModelStore.directoryURL()
        let archiveURL = directory.appendingPathComponent(VietTinyModelStore.archiveFileName)
        try Task.checkCancellation()
        try await VieNeuTurboModelClient.transfer(
            session: .shared,
            from: url,
            to: archiveURL,
            name: VietTinyModelStore.archiveFileName,
            expectedBytes: VietTinyModelStore.archiveByteCount
        ) { done, _ in
            report(done, total)
        }
        try verifyChecksum(of: archiveURL)
        try Task.checkCancellation()
        try install(archiveURL: archiveURL, in: directory)
        try? FileManager.default.removeItem(at: archiveURL)
        report(total, total)
        AppLogger.shared.log("⬇️ [VietTiny] Gói model đủ (24 giọng + rhythm + letters + lexicon)")
    }

    /// Giải nén vào thư mục tạm, kiểm đủ file đúng kích thước rồi thay gói cũ.
    private static func install(archiveURL: URL, in directory: URL) throws {
        let fileManager = FileManager.default
        let staging = directory.appendingPathComponent("staging-\(UUID().uuidString)", isDirectory: true)
        defer { try? fileManager.removeItem(at: staging) }
        try fileManager.createDirectory(at: staging, withIntermediateDirectories: true)
        try BackupZipArchive.extract(archive: archiveURL, to: staging)
        let stagedPackage = staging.appendingPathComponent("viettiny", isDirectory: true)
        for expected in VietTinyModelStore.expectedFileSizes {
            let url = stagedPackage.appendingPathComponent(expected.path)
            let size = Int64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? -1)
            guard size == expected.bytes else {
                AppLogger.shared.log("❌ [VietTiny] Gói thiếu/sai kích thước: \(expected.path) (\(size)/\(expected.bytes))")
                throw Failure.incompletePackage
            }
        }
        let package = try VietTinyModelStore.packageURL()
        if fileManager.fileExists(atPath: package.path) {
            try fileManager.removeItem(at: package)
        }
        try fileManager.moveItem(at: stagedPackage, to: package)
    }

    private static func verifyChecksum(of url: URL) throws {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        guard digest == VietTinyModelStore.archiveSHA256 else {
            try? FileManager.default.removeItem(at: url)
            AppLogger.shared.log("❌ [VietTiny] SHA-256 zip lệch: \(digest)")
            throw Failure.checksumMismatch
        }
    }
}
