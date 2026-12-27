import CryptoKit
import Foundation

/// Một lượt tải lên / tải về của **một** file, theo khúc 8 MB. Đứt giữa chừng thì lần sau chạy tiếp từ khúc dở.
struct MediaBackupTransfer: Sendable {
    /// Bội của 256 KB theo yêu cầu của Drive.
    private static let chunkSize: Int64 = 8 * 1024 * 1024
    /// Địa chỉ tải lên của Drive sống một tuần.
    private static let sessionLifetime: TimeInterval = 6 * 24 * 60 * 60

    let masterKey: SymmetricKey
    let report: @Sendable (Double) -> Void

    // MARK: - Tải lên

    /// `saveSession` lưu lượt dở (`nil` = xong hoặc bỏ).
    func upload(
        _ metadata: MediaBackupMetadata,
        resuming session: MediaBackupLocalState.UploadSession?,
        saveSession: @Sendable (MediaBackupLocalState.UploadSession?) async -> Void
    ) async throws -> MediaBackupRemoteFile {
        let sources = MediaBackupScanner.localFiles(for: metadata)
        guard let first = sources.first else { throw MediaBackupCipher.Failure.unreadableSource }
        let needsArchive = metadata.kind == .comic || metadata.kind == .nghiVoice
        let source = needsArchive ? try archive(sources, kind: metadata.kind) : first
        defer { if needsArchive { try? FileManager.default.removeItem(at: source) } }

        let size = BackupPaths.fileSize(at: source)
        let modifiedAt = Self.modificationDate(source)
        guard size > 0 else { throw MediaBackupCipher.Failure.unreadableSource }
        let handle = try FileHandle(forReadingFrom: source)
        defer { try? handle.close() }

        // ZIP đóng lại mỗi lượt nên byte có thể khác ⇒ không tải tiếp lượt cũ, tránh dùng lại muối cho dữ liệu khác.
        if let session, !needsArchive, session.sourceBytes == size, session.sourceModifiedAt == modifiedAt,
           Date().timeIntervalSince(session.startedAt) < Self.sessionLifetime {
            let cipher = MediaBackupCipher(masterKey: masterKey, salt: session.salt, plainSize: size)
            switch try await MediaBackupDriveClient.shared.uploadProgress(session: session.url, total: cipher.encryptedSize) {
            case .completed(let entry):
                await saveSession(nil)
                return Self.remoteFile(entry, metadata: metadata, byteCount: cipher.encryptedSize)
            case .continueFrom(let offset):
                if let file = try await send(handle, cipher: cipher, to: session.url, from: offset, metadata: metadata) {
                    try ensureUnchanged(source, size: size, modifiedAt: modifiedAt)
                    await saveSession(nil)
                    return file
                }
            case .expired:
                break
            }
            await saveSession(nil)
        }

        let salt = MediaBackupCipher.makeSalt()
        let cipher = MediaBackupCipher(masterKey: masterKey, salt: salt, plainSize: size)
        let url = try await MediaBackupDriveClient.shared.startUpload(
            name: MediaBackupCipher.opaqueName(for: metadata.key, masterKey: masterKey),
            description: try MediaBackupCipher.sealMetadata(metadata, masterKey: masterKey),
            byteCount: cipher.encryptedSize
        )
        if !needsArchive {
            await saveSession(MediaBackupLocalState.UploadSession(
                url: url, salt: salt, sourceBytes: size, sourceModifiedAt: modifiedAt, startedAt: Date()
            ))
        }
        guard let file = try await send(handle, cipher: cipher, to: url, from: 0, metadata: metadata) else {
            await saveSession(nil)
            throw MediaBackupDriveClient.Failure.missingSessionURL
        }
        await saveSession(nil)
        return file
    }

    /// `nil` khi địa chỉ tải lên hết hạn giữa chừng.
    private func send(
        _ handle: FileHandle, cipher: MediaBackupCipher, to url: URL, from start: Int64, metadata: MediaBackupMetadata
    ) async throws -> MediaBackupRemoteFile? {
        let total = cipher.encryptedSize
        var offset = start
        var stalled = 0
        while offset < total {
            try Task.checkCancellation()
            report(Double(offset) / Double(total))
            let chunk = try cipher.encryptedBytes(from: handle, offset: offset, length: Self.chunkSize)
            switch try await MediaBackupDriveClient.shared.sendChunk(chunk, to: url, offset: offset, total: total) {
            case .completed(let entry):
                return Self.remoteFile(entry, metadata: metadata, byteCount: total)
            case .continueFrom(let next):
                stalled = next > offset ? 0 : stalled + 1
                guard stalled < 3, next <= total else { throw MediaBackupDriveClient.Failure.invalidResponse }
                offset = next
            case .expired:
                return nil
            }
        }
        throw MediaBackupDriveClient.Failure.invalidResponse
    }

    private func ensureUnchanged(_ source: URL, size: Int64, modifiedAt: Date) throws {
        guard BackupPaths.fileSize(at: source) == size, Self.modificationDate(source) == modifiedAt else {
            throw MediaBackupCipher.Failure.unreadableSource
        }
    }

    /// Truyện tranh: cả thư mục sách. Giọng: hai file model.
    private func archive(_ sources: [URL], kind: MediaBackupMetadata.Kind) throws -> URL {
        let cache = MediaBackupLocalState.cacheURL
        let target = cache.appendingPathComponent("upload-\(UUID().uuidString).zip", isDirectory: false)
        if kind == .comic, let directory = sources.first {
            try BackupZipArchive.makeArchive(from: directory, to: target)
            return target
        }
        let staging = cache.appendingPathComponent("stage-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: staging) }
        for source in sources {
            try BackupZipArchive.stage(fileAt: source, entryName: source.lastPathComponent, in: staging)
        }
        try BackupZipArchive.makeArchive(from: staging, to: target)
        return target
    }

    // MARK: - Tải về

    func download(_ remote: MediaBackupRemoteFile) async throws {
        let client = MediaBackupDriveClient.shared
        let metadata = remote.metadata
        let header = try await client.readRange(fileId: remote.id, range: 0..<Int64(MediaBackupCipher.headerSize))
        let cipher = try MediaBackupCipher(masterKey: masterKey, header: header)
        guard cipher.encryptedSize == remote.byteCount else { throw MediaBackupCipher.Failure.damaged }

        let partial = try Self.partialURL(for: remote, fileExtension: metadata.fileExtension)
        if !FileManager.default.fileExists(atPath: partial.path) {
            guard FileManager.default.createFile(atPath: partial.path, contents: nil) else {
                throw CocoaError(.fileWriteUnknown)
            }
        }
        // Mỗi khung kiểm xong mới ghi ⇒ cỡ bản dở cho biết đã xong bao nhiêu khung.
        let frameSize = MediaBackupCipher.frameSize
        var frame = min(BackupPaths.fileSize(at: partial) / frameSize, cipher.frameCount)
        try Self.ensureFreeSpace(cipher.plainSize - frame * frameSize, needsExtraction: metadata.fileExtension == "zip")
        let handle = try FileHandle(forWritingTo: partial)
        defer { try? handle.close() }
        try handle.truncate(atOffset: UInt64(min(frame * frameSize, cipher.plainSize)))
        try handle.seekToEnd()
        while frame < cipher.frameCount {
            try Task.checkCancellation()
            report(Double(frame) / Double(cipher.frameCount))
            let last = min(frame + 2, cipher.frameCount)
            let range = cipher.encryptedRange(ofFrame: frame).lowerBound..<cipher.encryptedRange(ofFrame: last - 1).upperBound
            let data = try await client.readRange(fileId: remote.id, range: range)
            for index in frame..<last {
                let own = cipher.encryptedRange(ofFrame: index)
                let lower = data.startIndex + Int(own.lowerBound - range.lowerBound)
                let plain = try cipher.open(data[lower..<(lower + Int(own.upperBound - own.lowerBound))], frame: index)
                try handle.write(contentsOf: plain)
            }
            frame = last
        }
        try handle.synchronize()
        try handle.close()
        do {
            try await MediaBackupInstaller.install(partial, metadata: metadata)
        } catch {
            try? FileManager.default.removeItem(at: partial)
            throw error
        }
    }

    // MARK: - Tiện ích

    private static func remoteFile(
        _ entry: MediaBackupDriveClient.Entry, metadata: MediaBackupMetadata, byteCount: Int64
    ) -> MediaBackupRemoteFile {
        MediaBackupRemoteFile(id: entry.id, byteCount: byteCount, createdAt: Date(), metadata: metadata)
    }

    private static func partialURL(for remote: MediaBackupRemoteFile, fileExtension: String) throws -> URL {
        let directory = MediaBackupLocalState.cacheURL
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let ext = fileExtension.filter { $0.isLetter || $0.isNumber }
        return directory.appendingPathComponent("download-\(remote.id.sha256()).\(ext.isEmpty ? "bin" : ext)", isDirectory: false)
    }

    private static func ensureFreeSpace(_ bytes: Int64, needsExtraction: Bool) throws {
        let needed = bytes * (needsExtraction ? 2 : 1) + 100 * 1024 * 1024
        guard let available = VideoOfflineStore.availableCapacity(), available < needed else { return }
        throw NSError(domain: "MediaBackup", code: 507, userInfo: [
            NSLocalizedDescriptionKey: "Máy không đủ chỗ trống (cần khoảng \(BackupSizeEstimator.format(needed)))"
        ])
    }

    private static func modificationDate(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
    }
}
