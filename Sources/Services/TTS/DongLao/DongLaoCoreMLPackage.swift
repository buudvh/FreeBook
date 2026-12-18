import CryptoKit
import Foundation

/// Gói **decoder Core ML** của DongLao (1.3.1383): graph tĩnh f=8 viết lại bỏ `Sin`/`Pad`
/// (753 node, op đều có builder MLProgram của ORT 1.24 — spike 2026-12-19, SNR ~119 dB so
/// graph động) + trọng số external + golden tự kiểm. Tải từ kho dữ liệu app
/// `raikiri1498/TangCongCacData` thư mục `tts/donglao/coreml/` qua `AppDataRepository`,
/// kiểm kích thước + sha256 từng file payload theo hằng dưới đây (khuôn
/// `VieNeuCoreMLPackage`, nhưng danh sách file cố định trong code thay vì tin manifest tải
/// về — manifest chỉ tải kèm để tra cứu, không làm cổng nhận file).
///
/// Trên máy (`FreeBook/TTS/DongLao/CoreML/`, nằm trong thư mục DongLao nên màn Dung lượng
/// đã đếm):
/// - `Package/` — `decoder_f8.onnx` + `decoder.weights` (46.061.056 byte) + `golden.bin`
///   + `manifest.json`;
/// - `Cache/` — bản Core ML đã biên dịch (`ModelCacheDirectory` của ORT, ~46 MB);
/// - marker ở gốc: `compiling-<revision>` (đang biên dịch lần đầu), `verified-<revision>`
///   (JSON: đã qua golden SNR + partition), `disabled-<revision>` (tắt route cho revision
///   này — app chết giữa biên dịch / golden không qua / partition > 1; xem
///   `DongLaoCoreMLRoute`).
///
/// Gói chưa có trên kho ⇒ tải lỗi 404, route giữ ggml như thường, không lỗi đọc. Xoá model
/// DongLao (`DongLaoModelStore.deleteModel`) xoá luôn gói + cache + marker ở đây.
final class DongLaoCoreMLPackage: Sendable {
    /// **Ghim commit kho dữ liệu app** chứa `tts/donglao/coreml/`.
    ///
    /// TODO(cập nhật sau khi tải gói lên kho): hiện tạm ghim commit `302ec18e` (commit kho
    /// gần nhất đã biết, của ViPocket 1.3.1380) — tại commit đó thư mục `tts/donglao/coreml/`
    /// chưa tồn tại nên tải sẽ 404 và route Core ML tự tắt, đọc ggml như thường. Gói được
    /// tải lên kho xong thì đổi hằng này sang commit kho chứa gói (một chỗ duy nhất), các
    /// marker/cache theo revision tự làm mới. File payload đổi nội dung thì đổi cả
    /// `expectedFiles` (kích thước + sha256) cùng lúc.
    static let revision = "302ec18eacb99c697885215ae3bb0fe8453bbffa"
    /// Thư mục gói trong kho dữ liệu app.
    static let remoteDirectory = "tts/donglao/coreml"
    /// Dung lượng tải thêm ước lượng (weights 46,1 MB + graph/golden ~0,3 MB) — nhãn UI.
    static let downloadByteCount: Int64 = 46_387_037

    /// Một file payload bắt buộc: đúng kích thước + đúng sha256 mới nhận.
    struct ExpectedFile: Sendable {
        let name: String
        let bytes: Int64
        let sha256: String
    }

    /// File payload của gói f=8 (spike `package-coreml/`, sha256 đo 2026-12-19). Thứ tự tải:
    /// graph nhỏ trước để gói chưa có trên kho thì 404 ngay, khỏi chờ; weights lớn nhất sau.
    static let expectedFiles: [ExpectedFile] = [
        ExpectedFile(
            name: "decoder_f8.onnx", bytes: 198_993,
            sha256: "f533e5187fabfac3a42806c171b728266a65e090d332a45405965a74e41ec0e9"
        ),
        ExpectedFile(
            name: "golden.bin", bytes: 126_988,
            sha256: "853a5104d80ff7943d2710c6b521fbcf10e5893b8e9554b5130f149dd46df8df"
        ),
        ExpectedFile(
            name: "decoder.weights", bytes: 46_061_056,
            sha256: "e3b7abbe0058af29cd08ee40ed61f34c12cdf2fadf08805d94fe5f57af16b2c4"
        ),
    ]
    /// Manifest tải kèm để tra cứu (không cổng sha256: manifest sinh lại không được làm
    /// hỏng gói mà payload vẫn đúng hằng trên).
    static let manifestName = "manifest.json"

    enum PackageError: LocalizedError {
        case badURL(String)
        case checksum(String)

        var errorDescription: String? {
            switch self {
            case .badURL(let name): return "URL không hợp lệ cho \(name)"
            case .checksum(let name): return "\(name) sai sha256 — tải lại"
            }
        }
    }

    /// Nội dung `verified-<revision>`: bản biên dịch nào đã qua tự kiểm.
    struct VerifiedMarker: Codable, Sendable {
        let revision: String
        let goldenSNRdB: Double
        let compiledEntries: Int
        let verifiedAt: Date
    }

    let rootURL: URL
    let directory: URL
    let cacheDirectory: URL

    init() throws {
        rootURL = try DongLaoModelStore.directoryURL()
            .appendingPathComponent("CoreML", isDirectory: true)
        directory = rootURL.appendingPathComponent("Package", isDirectory: true)
        cacheDirectory = rootURL.appendingPathComponent("Cache", isDirectory: true)
    }

    func url(_ name: String) -> URL {
        directory.appendingPathComponent(name, isDirectory: false)
    }

    /// Đủ file payload đúng kích thước chưa (sha256 đã kiểm lúc tải; không băm lại 46 MB
    /// mỗi lần hỏi — khuôn `VieNeuCoreMLPackage.isComplete`).
    var isComplete: Bool {
        Self.expectedFiles.allSatisfy { Self.fileSize(at: url($0.name)) == $0.bytes }
    }

    var packageBytes: Int64 { Self.bytes(in: directory) }
    var cacheBytes: Int64 { Self.bytes(in: cacheDirectory) }

    /// Số bản Core ML đã biên dịch trong cache (1 graph f=8 ⇒ kỳ vọng đúng 1; > 1 nghĩa là
    /// graph bị cắt nhiều partition — route coi như hỏng, lui ggml).
    var compiledEntryCount: Int {
        VieNeuCoreMLCacheInventory.scan(cacheDirectory).filter { $0.compiledURL != nil }.count
    }

    // MARK: - Marker

    var compilingMarkerURL: URL {
        rootURL.appendingPathComponent("compiling-\(Self.revision)", isDirectory: false)
    }

    var verifiedMarkerURL: URL {
        rootURL.appendingPathComponent("verified-\(Self.revision)", isDirectory: false)
    }

    var disabledMarkerURL: URL {
        rootURL.appendingPathComponent("disabled-\(Self.revision)", isDirectory: false)
    }

    /// File log stderr ORT lúc tạo session (bảng partition) — chẩn đoán, ghi đè mỗi lần dựng.
    var partitionLogURL: URL {
        rootURL.appendingPathComponent("partition.log", isDirectory: false)
    }

    var hasCompilingMarker: Bool {
        FileManager.default.fileExists(atPath: compilingMarkerURL.path)
    }

    var verifiedMarker: VerifiedMarker? {
        guard let data = try? Data(contentsOf: verifiedMarkerURL),
              let marker = try? JSONDecoder().decode(VerifiedMarker.self, from: data),
              marker.revision == Self.revision else { return nil }
        return marker
    }

    /// Lý do tắt route cho revision này; `nil` = không tắt.
    var disabledReason: String? {
        guard let data = try? Data(contentsOf: disabledMarkerURL) else { return nil }
        let text = String(decoding: data, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? "đã tắt cho bản gói này" : text
    }

    func writeCompilingMarker() throws {
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try Data(Self.revision.utf8).write(to: compilingMarkerURL, options: .atomic)
    }

    func removeCompilingMarker() {
        try? FileManager.default.removeItem(at: compilingMarkerURL)
    }

    func writeVerifiedMarker(goldenSNRdB: Double, compiledEntries: Int) throws {
        let marker = VerifiedMarker(
            revision: Self.revision, goldenSNRdB: goldenSNRdB,
            compiledEntries: compiledEntries, verifiedAt: Date()
        )
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try JSONEncoder().encode(marker).write(to: verifiedMarkerURL, options: .atomic)
    }

    /// Tắt route cho revision này (kèm lý do cho UI/log). Chỉ gỡ khi người dùng tự bật lại
    /// ở màn chọn giọng hoặc xoá model — không tự thử lại mỗi lần mở app.
    func writeDisabledMarker(reason: String) {
        try? FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try? Data(reason.utf8).write(to: disabledMarkerURL, options: .atomic)
    }

    func removeDisabledMarker() {
        try? FileManager.default.removeItem(at: disabledMarkerURL)
    }

    /// Xoá bản biên dịch + dấu verified (gói đổi / chuẩn bị hỏng) — lần sau biên dịch +
    /// tự kiểm lại từ đầu. Không đụng marker disabled/compiling.
    func deleteCache() {
        try? FileManager.default.removeItem(at: cacheDirectory)
        try? FileManager.default.removeItem(at: verifiedMarkerURL)
    }

    /// Xoá toàn bộ dữ liệu Core ML của DongLao (gói + cache + mọi marker) — xoá model gọi.
    func deleteAll() {
        try? FileManager.default.removeItem(at: rootURL)
    }

    // MARK: - Tải gói

    /// Tải mọi file payload thiếu / sai; có file mới tải ⇒ xoá cache biên dịch + dấu
    /// verified (bản biên dịch cũ không còn chắc khớp gói). File đã đúng kích thước +
    /// sha256 thì giữ, không tải lại. Manifest tải cuối, lỗi thì bỏ qua (chỉ để tra cứu).
    func download(progress: @escaping @Sendable (String, Int64, Int64) -> Void) async throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let total = Self.expectedFiles.reduce(Int64(0)) { $0 + $1.bytes }
        var done: Int64 = 0
        var downloadedFiles = 0
        for file in Self.expectedFiles {
            try Task.checkCancellation()
            let destination = url(file.name)
            if Self.fileSize(at: destination) == file.bytes,
               (try? Self.sha256(of: destination)) == file.sha256 {
                done += file.bytes
                progress(file.name, done, total)
                continue
            }
            guard let source = AppDataRepository.url(
                path: "\(Self.remoteDirectory)/\(file.name)", revision: Self.revision
            ) else { throw PackageError.badURL(file.name) }
            try? FileManager.default.removeItem(at: destination)
            let base = done
            try await VieNeuTurboModelClient.transfer(
                session: .shared, from: source, to: destination, name: file.name,
                expectedBytes: file.bytes,
                progress: { completed, _ in progress(file.name, base + completed, total) }
            )
            guard try Self.sha256(of: destination) == file.sha256 else {
                try? FileManager.default.removeItem(at: destination)
                throw PackageError.checksum(file.name)
            }
            downloadedFiles += 1
            done += file.bytes
            progress(file.name, done, total)
        }
        if let manifestURL = AppDataRepository.url(
            path: "\(Self.remoteDirectory)/\(Self.manifestName)", revision: Self.revision
        ) {
            try? await VieNeuTurboModelClient.transfer(
                session: .shared, from: manifestURL, to: url(Self.manifestName),
                name: Self.manifestName, expectedBytes: nil, progress: nil
            )
        }
        if downloadedFiles > 0 { deleteCache() }
        AppLogger.shared.log(
            "🗣️ [DongLaoCoreML] Gói decoder sẵn sàng: \(Self.expectedFiles.count) file, "
                + "\(total) byte, tải \(downloadedFiles) file (revision \(Self.revision.prefix(8)))"
        )
    }

    // MARK: - Tiện ích file

    static func fileSize(at url: URL) -> Int64 {
        Int64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
    }

    /// sha256 (hex thường) của một file, đọc từng khối 1 MB.
    private static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let block = try handle.read(upToCount: 1 << 20), !block.isEmpty {
            hasher.update(data: block)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func bytes(in directory: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(
            at: directory, includingPropertiesForKeys: [.fileSizeKey]
        ) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in enumerator {
            total += fileSize(at: file)
        }
        return total
    }
}
