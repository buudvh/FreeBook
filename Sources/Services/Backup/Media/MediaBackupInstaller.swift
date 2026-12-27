import Foundation

/// Đặt file vừa tải về và giải mã vào đúng kho của nó. Chạy ngoài main.
enum MediaBackupInstaller {
    enum Failure: LocalizedError {
        case invalidContent

        var errorDescription: String? { "Nội dung file tải về không đúng" }
    }

    /// `file` là file tạm của lượt tải, được **chuyển** đi.
    static func install(_ file: URL, metadata: MediaBackupMetadata) async throws {
        switch metadata.kind {
        case .video:
            try await LocalVideoImporter.installEpisode(
                from: file, bookId: metadata.ownerId, index: metadata.part, title: metadata.partTitle
            )
        case .comic:
            try installComic(file, bookId: metadata.ownerId)
        case .music:
            try TTSMusicLibrary.restoreFile(from: file, fileName: metadata.ownerId)
        case .nghiVoice:
            try installVoice(file, voiceId: metadata.ownerId)
            await MainActor.run { NghiVoiceDirectory.shared.reload() }
        }
    }

    private static func installComic(_ archive: URL, bookId: String) throws {
        let extracted = try extract(archive)
        defer { try? FileManager.default.removeItem(at: extracted) }
        try ComicOfflineStore.installBook(fromExtracted: extracted, bookId: bookId)
    }

    private static func installVoice(_ archive: URL, voiceId: String) throws {
        guard VieNeuTurboModelStore.isSafeVoiceId(voiceId) else { throw Failure.invalidContent }
        let extracted = try extract(archive)
        defer { try? FileManager.default.removeItem(at: extracted) }
        let outcome = NghiVoiceImporter.importPairs([NghiVoiceImporter.Pair(
            onnxURL: extracted.appendingPathComponent("\(voiceId).onnx"),
            jsonURL: extracted.appendingPathComponent("\(voiceId).onnx.json"),
            voiceId: voiceId
        )])
        guard outcome.copiedFiles == 2 else { throw Failure.invalidContent }
    }

    private static func extract(_ archive: URL) throws -> URL {
        let directory = MediaBackupLocalState.cacheURL.appendingPathComponent("extract-\(UUID().uuidString)", isDirectory: true)
        do {
            try BackupZipArchive.extract(archive: archive, to: directory)
        } catch {
            try? FileManager.default.removeItem(at: directory)
            throw error
        }
        try? FileManager.default.removeItem(at: archive)
        return directory
    }
}
