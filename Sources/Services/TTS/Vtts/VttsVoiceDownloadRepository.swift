import Foundation
import Observation

/// **Giọng vtts tải thêm** (1.3.1304) — chủ duy nhất của thư mục `Application Support/FreeBook/TTS/VttsDownloads/`: mỗi giọng
/// của `VttsVoice.downloadable` là đúng một file mang tên ghim (`VttsVoice.Download.fileName`). File lạ trong thư mục không
/// được tính là giọng.
///
/// - Tải từ kho `AppDataRepository` theo commit ghim (`VttsVoice.downloadURL`) qua `VieNeuTurboModelClient.transfer` (tiến
///   độ theo byte, kiểm kích thước) vào một file **tạm** ngoài thư mục, rồi kiểm sha256 → nạp thử + đọc một câu bằng runtime
///   vtts của app (`VttsRuntime.validateModel`, khuôn nhập giọng) → mới đặt vào thư mục ⇒ thư mục không bao giờ có file cụt /
///   sai, và "có file" = giọng dùng được (`isInstalled` chỉ `stat`). Không có `.partial` nằm lại trong thư mục ⇒ Dọn rác
///   không đụng giọng đã tải.
/// - Huỷ (■ của hàng đang tải) ⇒ `Task` huỷ ⇒ `URLSession` dừng, file tạm bị xoá.
/// - Xoá giọng đang dùng: dừng phiên (nếu trình đọc vtts đang đọc giọng đó) → xoá file → nhả handle → về giọng mặc định —
///   như `VttsImportedVoiceRepository.delete`.
/// - Không vào Sao lưu (như model NghiTTS / VieNeu tải về). Màn Dung lượng đếm chung dòng "vtts" với giọng tự nhập.
/// - Đọc đĩa **ngoài main** (`reload()`); View chỉ đọc `installedBytes` / `progress`.
@MainActor
@Observable
final class VttsVoiceDownloadRepository {
    static let shared = VttsVoiceDownloadRepository()

    enum DownloadError: LocalizedError {
        case badURL
        case checksumMismatch
        case invalidModel(String)
        case fileFailed(String)

        var errorDescription: String? {
            switch self {
            case .badURL:
                return "Địa chỉ tải giọng không hợp lệ."
            case .checksumMismatch:
                return "File giọng tải về không khớp mã kiểm tra — thử tải lại."
            case .invalidModel(let reason):
                return "File giọng tải về không đọc được bằng vtts: \(reason)"
            case .fileFailed(let reason):
                return "Không lưu được file giọng: \(reason)"
            }
        }
    }

    /// Id giọng đã có file → số byte trên đĩa.
    private(set) var installedBytes: [String: Int64] = [:]
    private(set) var hasLoaded = false
    /// Giọng đang tải → phần đã tải 0…1 (`nil` = chưa biết tổng).
    private(set) var progress: [String: Double?] = [:]
    @ObservationIgnored private var tasks: [String: Task<Result<Void, any Error>, Never>] = [:]
    @ObservationIgnored private var reloadTask: Task<Void, Never>?
    @ObservationIgnored private var needsAnotherReload = false

    private init() {}

    // MARK: - Đường dẫn (gọi được ở mọi luồng)

    /// `Application Support/FreeBook/TTS/VttsDownloads` — cạnh `TTS/Vtts` (giọng tự nhập). Không tạo thư mục.
    nonisolated static var directoryURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("FreeBook/TTS/VttsDownloads", isDirectory: true)
    }

    /// File của giọng tải thêm; `nil` với giọng khác.
    nonisolated static func fileURL(for voice: VttsVoice) -> URL? {
        guard let download = voice.download, let directory = directoryURL else { return nil }
        return directory.appendingPathComponent(download.fileName, isDirectory: false)
    }

    nonisolated static func isInstalled(_ voice: VttsVoice) -> Bool {
        guard let url = fileURL(for: voice) else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    /// Tên file là giọng của danh mục — màn Dung lượng đếm giọng.
    nonisolated static func isCatalogFileName(_ name: String) -> Bool {
        VttsVoice.downloadable.contains { $0.download?.fileName == name }
    }

    // MARK: - Trạng thái

    func isInstalled(id: String) -> Bool {
        installedBytes[id] != nil
    }

    /// Đọc `progress` (được quan sát), không đọc `tasks` (`@ObservationIgnored`): hai thứ đặt / xoá cùng nhịp main.
    func isDownloading(id: String) -> Bool {
        progress.keys.contains(id)
    }

    /// Đọc lại thư mục ngoài main. Gọi chồng lúc đang đọc ⇒ đọc thêm một lượt sau khi lượt đang chạy xong.
    func reload() {
        guard reloadTask == nil else {
            needsAnotherReload = true
            return
        }
        reloadTask = Task { [weak self] in
            let loaded = await Task.detached(priority: .userInitiated) { VttsVoiceDownloadRepository.readInstalled() }.value
            guard let self else { return }
            self.installedBytes = loaded
            self.hasLoaded = true
            self.reloadTask = nil
            if self.needsAnotherReload {
                self.needsAnotherReload = false
                self.reload()
            }
        }
    }

    // MARK: - Tải / huỷ / xoá

    /// Tải giọng (đang tải ⇒ chờ chính lượt đó). Kết quả `CancellationError` khi người dùng huỷ.
    func download(_ voice: VttsVoice) async -> Result<Void, any Error> {
        guard voice.download != nil else { return .success(()) }
        if let running = tasks[voice.id] { return await running.value }
        let id = voice.id
        progress[id] = .some(nil)
        let task = Task<Result<Void, any Error>, Never> {
            await Self.perform(voice) { [weak self] fraction in
                Task { @MainActor in self?.reportProgress(id: id, fraction: fraction) }
            }
        }
        tasks[id] = task
        let outcome = await task.value
        tasks[id] = nil
        progress[id] = nil
        reload()
        return outcome
    }

    func cancel(_ voice: VttsVoice) {
        tasks[voice.id]?.cancel()
    }

    /// Xoá giọng tải thêm. Đúng giọng trình đọc vtts đang dùng (kể cả tạm dừng) ⇒ dừng phiên trước, kẻo đoạn kế nạp lại file
    /// vừa xoá. Giọng đang chọn (trình đọc chính hay giọng dự phòng) ⇒ về giọng mặc định.
    func delete(_ voice: VttsVoice) throws {
        guard let url = Self.fileURL(for: voice) else { return }
        let tts = TTSManager.shared
        let isCurrent = tts.vttsDisplayedVoice().id == voice.id
        if isCurrent, tts.tool == TTSManager.VttsSettings.tool, tts.isPlaying || tts.showFloatingWidget {
            AppLogger.shared.log("⏹️ [Vtts] Dừng TTS trước khi xoá giọng đang đọc")
            tts.stop()
        }
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        VttsRuntime.shared.release(voiceId: voice.id)
        if isCurrent { tts.selectVttsVoice(.defaultVoice) }
        AppLogger.shared.log("🗑️ [Vtts] Đã xoá giọng tải thêm \(voice.id) (\(voice.fileName))")
        reload()
    }

    private func reportProgress(id: String, fraction: Double?) {
        guard tasks[id] != nil else { return }
        progress[id] = .some(fraction)
    }

    // MARK: - Ngoài main

    private nonisolated static func readInstalled() -> [String: Int64] {
        var result: [String: Int64] = [:]
        for voice in VttsVoice.downloadable {
            guard let url = fileURL(for: voice),
                  let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize else { continue }
            result[voice.id] = Int64(size)
        }
        return result
    }

    /// Tải → kiểm sha → nạp thử → đặt vào thư mục. File tạm luôn bị xoá.
    private nonisolated static func perform(
        _ voice: VttsVoice,
        progress: @escaping @Sendable (Double?) -> Void
    ) async -> Result<Void, any Error> {
        guard let download = voice.download, let source = voice.downloadURL else { return .failure(DownloadError.badURL) }
        let staging = FileManager.default.temporaryDirectory
            .appendingPathComponent("vtts-download-\(UUID().uuidString).\(VttsVoice.fileExtension)", isDirectory: false)
        defer { try? FileManager.default.removeItem(at: staging) }
        AppLogger.shared.log("⬇️ [Vtts] Tải giọng \(voice.id) (\(download.fileName))")
        do {
            try await VieNeuTurboModelClient.transfer(
                session: .shared,
                from: source,
                to: staging,
                name: download.fileName,
                expectedBytes: download.byteCount,
                progress: { done, total in
                    progress(total > 0 ? min(1, Double(done) / Double(total)) : nil)
                }
            )
            try Task.checkCancellation()
            let digest = try LACModelStore.sha256Hex(ofFileAt: staging)
            guard digest.lowercased() == download.sha256 else {
                AppLogger.shared.log("❌ [Vtts] Giọng \(voice.id) tải về lệch sha256: \(digest)")
                return .failure(DownloadError.checksumMismatch)
            }
            do {
                _ = try await VttsRuntime.shared.validateModel(at: staging)
            } catch {
                AppLogger.shared.log("❌ [Vtts] Giọng \(voice.id) tải về không nạp được: \(error.localizedDescription)")
                return .failure(DownloadError.invalidModel(error.localizedDescription))
            }
            try Task.checkCancellation()
            try place(staging, for: voice)
        } catch {
            if Task.isCancelled || (error as? URLError)?.code == .cancelled || error is CancellationError {
                AppLogger.shared.log("⏹️ [Vtts] Huỷ tải giọng \(voice.id)")
                return .failure(CancellationError())
            }
            AppLogger.shared.log("❌ [Vtts] Tải giọng \(voice.id) lỗi: \(error.localizedDescription)")
            return .failure(error)
        }
        // Handle cũ (nếu có) trỏ file vừa thay ⇒ nhả để lượt đọc kế nạp file mới.
        VttsRuntime.shared.release(voiceId: voice.id)
        AppLogger.shared.log("🗣️ [Vtts] Đã tải giọng \(voice.id) (\(download.byteCount) byte)")
        return .success(())
    }

    private nonisolated static func place(_ staged: URL, for voice: VttsVoice) throws {
        guard let directory = directoryURL, let target = fileURL(for: voice) else {
            throw DownloadError.fileFailed("không có thư mục giọng")
        }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: target.path) {
                _ = try FileManager.default.replaceItemAt(target, withItemAt: staged)
            } else {
                try FileManager.default.moveItem(at: staged, to: target)
            }
        } catch {
            throw DownloadError.fileFailed(error.localizedDescription)
        }
    }
}
