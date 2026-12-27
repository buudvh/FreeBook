import Foundation
import SwiftData

/// Đối chiếu file nhập từ máy (phim, truyện tranh, nhạc nền, giọng NghiTTS) với danh sách trên Drive. Chạy ngoài main.
enum MediaBackupScanner {
    struct LocalBook: Sendable {
        let bookId: String
        let title: String
        let kind: MediaBackupMetadata.Kind
    }

    private struct LocalPart {
        let metadata: MediaBackupMetadata
        let isLocal: Bool
    }

    static func localBooks(container: ModelContainer) -> [LocalBook] {
        let context = ModelContext(container)
        do {
            return try context.fetch(FetchDescriptor<Book>()).compactMap { book in
                let kind: MediaBackupMetadata.Kind
                switch LocalMediaPackage.contentKind(packageId: book.extensionPackageId) {
                case .video: kind = .video
                case .comic: kind = .comic
                default: return nil
                }
                return LocalBook(bookId: book.bookId, title: DisplayTextFormatter.titleCase(book.title), kind: kind)
            }
        } catch {
            AppLogger.shared.log("❌ [MediaBackup] Không đọc được danh sách phim: \(error.localizedDescription)")
            return []
        }
    }

    static func entries(books: [LocalBook], remoteFiles: [MediaBackupRemoteFile], seenKeys: Set<String>) async -> [MediaBackupEntry] {
        // Danh sách trên Drive xếp cũ trước ⇒ trùng khoá thì lấy bản mới nhất.
        let remoteByKey = Dictionary(remoteFiles.map { ($0.metadata.key, $0) }, uniquingKeysWith: { _, newer in newer })
        var remoteByOwner: [String: [MediaBackupRemoteFile]] = [:]
        for file in remoteByKey.values {
            remoteByOwner[ownerId(file.metadata), default: []].append(file)
        }

        var result: [MediaBackupEntry] = []
        var usedOwners = Set<String>()
        for book in books {
            let owner = "\(book.kind.rawValue)|\(book.bookId)"
            usedOwners.insert(owner)
            let onDrive = remoteByOwner[owner] ?? []
            let parts = book.kind == .video ? await videoParts(book, onDrive: onDrive) : [comicPart(book)]
            guard !parts.isEmpty else { continue }
            result.append(entry(title: book.title, parts: parts, remoteByKey: remoteByKey))
        }
        for part in musicParts() + voiceParts() {
            usedOwners.insert(ownerId(part.metadata))
            result.append(entry(title: part.metadata.ownerTitle, parts: [part], remoteByKey: remoteByKey))
        }
        for (owner, files) in remoteByOwner where !usedOwners.contains(owner) {
            guard let first = files.first?.metadata else { continue }
            let parts = files.sorted { $0.metadata.part < $1.metadata.part }
                .map { MediaBackupEntry.Part(metadata: $0.metadata, isLocal: false, remote: $0) }
            // Phim / truyện không còn hàng trong thư viện thì tải về cũng không có chỗ gắn. Nhạc / giọng từng có trên máy
            // này mà nay mất là người dùng đã xoá.
            let isBook = first.kind == .video || first.kind == .comic
            result.append(MediaBackupEntry(
                kind: first.kind, ownerId: first.ownerId, title: first.ownerTitle, parts: parts,
                isDetached: isBook || seenKeys.contains(first.key)
            ))
        }
        return result.sorted { lhs, rhs in
            let left = order(lhs), right = order(rhs)
            return left == right ? lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending : left < right
        }
    }

    /// File trên máy của một phần; loại nhiều file trả nhiều URL (đóng ZIP trước khi mã hoá).
    static func localFiles(for metadata: MediaBackupMetadata) -> [URL] {
        switch metadata.kind {
        case .video:
            guard let manifest = VideoOfflineStore.manifest(bookId: metadata.ownerId, episodeIndex: metadata.part) else { return [] }
            return [VideoOfflineStore.existingFileURL(
                bookId: metadata.ownerId, episodeIndex: metadata.part, file: manifest.entryFile
            )].compactMap { $0 }
        case .comic:
            return [ComicOfflineStore.bookDirectoryURL(bookId: metadata.ownerId)]
        case .music:
            return [TTSMusicLibrary.url(soundId: TTSMusicSound.custom(fileName: metadata.ownerId).id)].compactMap { $0 }
        case .nghiVoice:
            guard let store = try? ModelStore(), store.modelExists(for: metadata.ownerId) else { return [] }
            return ["onnx", "onnx.json"].map { store.modelURL(for: metadata.ownerId, extension: $0) }
        }
    }

    // MARK: - Từng loại

    private static func videoParts(_ book: LocalBook, onDrive: [MediaBackupRemoteFile]) async -> [LocalPart] {
        let chapters = (try? await ChapterStore.shared.fetchOrderedTOC(bookId: book.bookId)) ?? []
        // Bản sao lưu không kèm mục lục ⇒ lấy danh sách tập từ Drive.
        guard !chapters.isEmpty else { return onDrive.map { LocalPart(metadata: $0.metadata, isLocal: false) } }
        return chapters.filter { !$0.isSection }.map { chapter in
            let manifest = VideoOfflineStore.manifest(bookId: book.bookId, episodeIndex: chapter.index)
            let file = manifest.flatMap {
                VideoOfflineStore.existingFileURL(bookId: book.bookId, episodeIndex: chapter.index, file: $0.entryFile)
            }
            return LocalPart(
                metadata: MediaBackupMetadata(
                    kind: .video, ownerId: book.bookId, part: chapter.index, ownerTitle: book.title,
                    partTitle: chapter.title, fileExtension: file?.pathExtension ?? "mp4",
                    sourceBytes: file.map { BackupPaths.fileSize(at: $0) } ?? 0
                ),
                isLocal: file != nil
            )
        }
    }

    private static func comicPart(_ book: LocalBook) -> LocalPart {
        let isLocal = ComicOfflineStore.hasDownloadedChapters(bookId: book.bookId)
        return LocalPart(
            metadata: MediaBackupMetadata(
                kind: .comic, ownerId: book.bookId, part: 0, ownerTitle: book.title, partTitle: "", fileExtension: "zip",
                sourceBytes: isLocal ? treeSize(ComicOfflineStore.bookDirectoryURL(bookId: book.bookId)) : 0
            ),
            isLocal: isLocal
        )
    }

    private static func musicParts() -> [LocalPart] {
        TTSMusicLibrary.customSounds().compactMap { sound in
            guard let fileName = TTSMusicSound.customFileName(id: sound.id),
                  let url = TTSMusicLibrary.url(soundId: sound.id) else { return nil }
            return LocalPart(
                metadata: MediaBackupMetadata(
                    kind: .music, ownerId: fileName, part: 0, ownerTitle: sound.title, partTitle: "",
                    fileExtension: url.pathExtension, sourceBytes: BackupPaths.fileSize(at: url)
                ),
                isLocal: true
            )
        }
    }

    /// Chỉ giọng tự nhập: giọng trong danh mục của app tải lại được.
    private static func voiceParts() -> [LocalPart] {
        guard let store = try? ModelStore() else { return [] }
        let catalogIds = Set(NghiTTSClient.fallbackVietnameseVoices.map(\.id))
        return store.getLocalVoiceIDs().filter { !catalogIds.contains($0) }.map { id in
            LocalPart(
                metadata: MediaBackupMetadata(
                    kind: .nghiVoice, ownerId: id, part: 0, ownerTitle: NghiVoiceDirectory.displayName(forLocalId: id),
                    partTitle: "", fileExtension: "zip", sourceBytes: store.bytesForVoice(id)
                ),
                isLocal: true
            )
        }
    }

    // MARK: - Tiện ích

    private static func entry(
        title: String, parts: [LocalPart], remoteByKey: [String: MediaBackupRemoteFile]
    ) -> MediaBackupEntry {
        MediaBackupEntry(
            kind: parts[0].metadata.kind,
            ownerId: parts[0].metadata.ownerId,
            title: title,
            parts: parts.map {
                MediaBackupEntry.Part(metadata: $0.metadata, isLocal: $0.isLocal, remote: remoteByKey[$0.metadata.key])
            },
            isDetached: false
        )
    }

    private static func ownerId(_ metadata: MediaBackupMetadata) -> String {
        "\(metadata.kind.rawValue)|\(metadata.ownerId)"
    }

    /// Phim, truyện tranh, nhạc, giọng; mục đã xoá trong app nằm cuối.
    private static func order(_ entry: MediaBackupEntry) -> Int {
        let kind = MediaBackupMetadata.Kind.allCases.firstIndex(of: entry.kind) ?? 0
        return entry.isDetached ? kind + 100 : kind
    }

    static func treeSize(_ root: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        var total: Int64 = 0
        for case let url as URL in enumerator { total += BackupPaths.fileSize(at: url) }
        return total
    }
}
