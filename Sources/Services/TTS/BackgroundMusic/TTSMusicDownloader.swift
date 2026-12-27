import Foundation
import Observation

/// Tải từng tiếng nền về `TTSMusicLibrary.downloadsURL`, kiểm kích thước + sha256 rồi mới đặt vào thư mục ⇒ có file là
/// phát được. Màn "Nhạc nền" gọi khi bấm ô; `TTSMusicPlayer` gọi khi tiếng đang chọn chưa có trên máy (vừa cập nhật app
/// hoặc khôi phục từ máy khác).
@MainActor
@Observable
final class TTSMusicDownloader {
    static let shared = TTSMusicDownloader()

    enum DownloadError: LocalizedError {
        case notInManifest
        case checksumMismatch

        var errorDescription: String? {
            switch self {
            case .notInManifest: return "Không có link tải của tiếng này."
            case .checksumMismatch: return "File tải về không khớp mã kiểm tra."
            }
        }
    }

    private(set) var downloadedIds: Set<String>
    private(set) var downloadingIds: Set<String> = []
    @ObservationIgnored private var tasks: [String: Task<Result<Void, any Error>, Never>] = [:]
    /// Trình phát hỏi lại nhiều lần trong một lượt đọc: lỗi xong thì nghỉ, không tải dồn dập lúc mất mạng.
    @ObservationIgnored private var lastFailure: [String: Date] = [:]
    private static let retryDelay: TimeInterval = 120

    private init() {
        downloadedIds = TTSMusicLibrary.downloadedIds()
    }

    /// Đang tải ⇒ chờ chính lượt đó. Xong thì trình phát tự cập nhật.
    func download(id: String) async -> Result<Void, any Error> {
        if let running = tasks[id] { return await running.value }
        guard let track = TTSMusicTrack.find(id) else { return .failure(DownloadError.notInManifest) }
        guard TTSMusicLibrary.url(soundId: id) == nil else {
            downloadedIds.insert(id)
            return .success(())
        }
        downloadingIds.insert(id)
        let task = Task { await Self.perform(track) }
        tasks[id] = task
        let outcome = await task.value
        tasks[id] = nil
        downloadingIds.remove(id)
        switch outcome {
        case .success:
            lastFailure[id] = nil
            downloadedIds.insert(id)
            TTSMusicPlayer.shared.refresh()
        case .failure(let error):
            lastFailure[id] = Date()
            AppLogger.shared.log("❌ [TTSMusic] Không tải được \(id): \(error.localizedDescription)")
        }
        return outcome
    }

    func downloadForPlayback(id: String) {
        guard tasks[id] == nil, TTSMusicTrack.find(id) != nil else { return }
        if let failedAt = lastFailure[id], Date().timeIntervalSince(failedAt) < Self.retryDelay { return }
        Task { _ = await download(id: id) }
    }

    func delete(id: String) throws {
        guard let url = TTSMusicLibrary.url(soundId: id) else { return }
        try FileManager.default.removeItem(at: url)
        downloadedIds.remove(id)
    }

    private nonisolated static func perform(_ track: TTSMusicTrack) async -> Result<Void, any Error> {
        let name = track.fileName
        func value(_ key: String) -> String? {
            AppDataManifest.fileString(TTSMusicTrack.manifestPath, named: name, key: key)
        }
        guard let source = value("url").flatMap(URL.init(string:)), let sha256 = value("sha256") else {
            return .failure(DownloadError.notInManifest)
        }
        let staging = FileManager.default.temporaryDirectory
            .appendingPathComponent("tts-music-\(UUID().uuidString).m4a", isDirectory: false)
        defer { try? FileManager.default.removeItem(at: staging) }
        do {
            try await VieNeuTurboModelClient.transfer(
                session: .shared,
                from: source,
                to: staging,
                name: name,
                expectedBytes: AppDataManifest.fileInt64(TTSMusicTrack.manifestPath, named: name, key: "sizeBytes"),
                progress: nil
            )
            guard try LACModelStore.sha256Hex(ofFileAt: staging).lowercased() == sha256 else {
                return .failure(DownloadError.checksumMismatch)
            }
            try TTSMusicLibrary.storeDownload(staging, for: track)
            AppLogger.shared.log("⬇️ [TTSMusic] Đã tải \(track.id)")
            return .success(())
        } catch {
            return .failure(error)
        }
    }
}
