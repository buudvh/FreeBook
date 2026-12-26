import Foundation
import SwiftData

/// Đọc file `.fbbackup` rồi **gộp** vào dữ liệu đang có. Không xoá, không ghi đè cái local đã có:
/// truyện/kho/ext trùng thì giữ bản của máy, chỉ thêm phần thiếu.
///
/// Chia hai pha để UI kịp hỏi lại người dùng: `prepare` giải nén + đọc `manifest.json`, còn
/// `restore()` mới thật sự ghi. Người gọi chịu trách nhiệm `cleanUp()` thư mục tạm.
public actor BackupRestoreWorker {
    public struct Prepared: Sendable {
        public let directory: URL
        public let manifest: BackupManifest
        public let bookIdBySlug: [String: String]

        public func cleanUp() {
            try? FileManager.default.removeItem(at: directory)
        }
    }

    public struct Options: Sendable {
        public var scopes: Set<BackupScope>
        public var overwriteSharedDictionaries: Bool
        /// Có ghi khối `settings/user_defaults.plist` **và** các file `config/*.json` (quy tắc mục
        /// lục, công cụ tra cứu nhanh) vào máy hay không. Là cờ riêng chứ không phải một
        /// `BackupScope` — xem `BackupSettingsArchiver`.
        public var restoreSettings: Bool

        public init(
            scopes: Set<BackupScope>,
            overwriteSharedDictionaries: Bool = false,
            restoreSettings: Bool = true
        ) {
            self.scopes = scopes.union([.books])
            self.overwriteSharedDictionaries = overwriteSharedDictionaries
            self.restoreSettings = restoreSettings
        }
    }

    public struct Outcome: Sendable {
        public let library: BackupLibraryWriter.Report
        public let chapters: BackupChapterRestorer.Outcome
        public let covers: BackupCoverArchiver.Report
        public let dictionaries: BackupDictionaryRestorer.Report
        public let settings: BackupSettingsArchiver.Report
        public let config: BackupConfigArchiver.Report

        public var errors: [String] {
            library.errors + chapters.errors + covers.errors + dictionaries.errors
                + settings.errors + config.errors
        }
    }

    public enum Failure: LocalizedError {
        case missingManifest
        case unsupportedSchema(Int)

        public var errorDescription: String? {
            switch self {
            case .missingManifest:
                return "File sao lưu không hợp lệ (thiếu manifest.json)"
            case .unsupportedSchema(let version):
                return "File sao lưu thuộc phiên bản mới hơn (schema \(version)) — hãy cập nhật app"
            }
        }
    }

    private let container: ModelContainer
    private let prepared: Prepared
    private let options: Options
    private let report: @Sendable (BackupProgress) -> Void

    public init(
        container: ModelContainer,
        prepared: Prepared,
        options: Options,
        report: @escaping @Sendable (BackupProgress) -> Void = { _ in }
    ) {
        self.container = container
        self.prepared = prepared
        self.options = options
        self.report = report
    }

    /// Giải nén ra thư mục tạm và đọc manifest. Ném lỗi thì thư mục tạm đã được dọn.
    public static func prepare(archive: URL) throws -> Prepared {
        let staging = try BackupPaths.makeWorkingDirectory(prefix: "fb-backup-restore")
        do {
            try BackupZipArchive.extract(archive: archive, to: staging)
            let decoder = BackupPayload.makeDecoder()

            guard let manifestData = BackupZipArchive.readStaged(entryName: BackupPaths.manifest, in: staging) else {
                throw Failure.missingManifest
            }
            let manifest = try decoder.decode(BackupManifest.self, from: manifestData)
            guard manifest.isSupported else {
                throw Failure.unsupportedSchema(manifest.schemaVersion)
            }

            var bookIdBySlug: [String: String] = [:]
            if let slugData = BackupZipArchive.readStaged(entryName: BackupPaths.slugs, in: staging),
               let entries = try? decoder.decode([BackupPayload.SlugEntry].self, from: slugData) {
                for entry in entries { bookIdBySlug[entry.slug] = entry.bookId }
            }

            return Prepared(directory: staging, manifest: manifest, bookIdBySlug: bookIdBySlug)
        } catch {
            try? FileManager.default.removeItem(at: staging)
            throw error
        }
    }

    public func restore() async -> Outcome {
        var library = BackupLibraryWriter.Report()
        var chapters = BackupChapterRestorer.Outcome()

        let books = decode([BackupPayload.BookRecord].self, entry: BackupPaths.books) ?? []
        // Archive tạo trước 1.3.328 không có file này — không có bộ sưu tập nào là chuyện bình thường.
        let collections = decode([BackupPayload.CollectionRecord].self, entry: BackupPaths.collections) ?? []

        if options.scopes.contains(.extensions) {
            library.merge(await restoreExtensionsAndRepositories())
        }
        // Sau khi nguồn đã cài lại (cần `bookSourceUrl` để khớp trạng thái nguồn), trước khi sách được mở.
        let legadoState = BackupLegadoStateArchiver.restore(
            from: prepared.directory, bookIds: books.map { $0.bookId }, includeSources: options.scopes.contains(.extensions)
        )
        library.errors.append(contentsOf: legadoState.errors)

        library.merge(await restoreBooks(books))

        let capturedContainer = container
        if !collections.isEmpty {
            let collectionReport = await MainActor.run {
                BackupLibraryWriter(container: capturedContainer).restoreCollections(collections)
            }
            library.merge(collectionReport)
        }
        // Playlist + dấu trang / ghi chú đi kèm nhóm `.books`, gộp chứ không ghi đè (`Backup…Archiver`).
        let playlistErrors = await BackupPlaylistArchiver.restore(from: prepared.directory)
            + BackupAnnotationArchiver.restore(from: prepared.directory) + BackupReadingStatsArchiver.restore(from: prepared.directory)
        library.errors.append(contentsOf: playlistErrors)

        await restoreChapters(books: books, library: &library, chapters: &chapters)

        report(BackupProgress(phase: .restoringCovers, totalUnits: books.count))
        let covers = BackupCoverArchiver.restore(
            books: books,
            bookIdBySlug: prepared.bookIdBySlug,
            from: prepared.directory
        )

        report(BackupProgress(phase: .restoringDictionaries))
        let dictionaries = BackupDictionaryRestorer.restore(
            from: prepared.directory,
            scopes: options.scopes,
            bookIdBySlug: prepared.bookIdBySlug,
            overwriteShared: options.overwriteSharedDictionaries
        )
        await reloadDictionariesIfNeeded(dictionaries)

        // Ghi cài đặt sau cùng: các bước trên không đọc `UserDefaults`, còn manager đang chạy thì
        // vẫn giữ giá trị cũ trong bộ nhớ nên cài đặt chỉ áp đủ sau khi mở lại app. Quy tắc mục lục
        // là ngoại lệ có hiệu lực ngay: `TranslateUtils.saveTOCRules` tự dọn cache của chính nó.
        let settings = options.restoreSettings
            ? BackupSettingsArchiver.restore(from: prepared.directory)
            : BackupSettingsArchiver.Report()
        // Bộ ngoặc chung và công tắc token rule nằm trong `UserDefaults` và được đọc lại ở mỗi lượt dịch ⇒ dọn
        // cache dịch để chúng có hiệu lực ngay (1.3.692), không chờ mở lại app.
        if settings.restoredKeys > 0 {
            TranslateUtils.clearCache()
            TranslationManager.shared.notifyRulesDidUpdate()
        }
        let config = options.restoreSettings
            ? BackupConfigArchiver.restore(from: prepared.directory)
            : BackupConfigArchiver.Report()

        await MainActor.run {
            NotificationCenter.default.post(name: Notification.Name("extensionDidUpdate"), object: nil)
            PinnedBookOrderStore.shared.reloadFromDefaults() // thứ tự nhóm ghim vừa khôi phục ⇒ RAM theo bản mới
        }

        AppLogger.shared.log(
            "♻️ [Restore] \(library.insertedBooks) truyện mới, \(library.skippedBooks) bỏ qua, "
            + "\(chapters.restoredChapters) chương, \(chapters.restoredCachedChapters) chương có nội dung, "
            + "\(covers.restoredCovers) bìa (\(covers.skippedCovers) đã có), "
            + "\(library.insertedRepositories) kho, \(library.upsertedExtensions) ext, "
            + "\(library.restoredExtensionPins) ghim ext, \(library.restoredLocalStorageNamespaces) localStorage ext, "
            + "\(library.insertedCollections) bộ sưu tập, "
            + "\(dictionaries.customFiles + dictionaries.bookFiles + dictionaries.sharedFiles) file từ điển, "
            + "\(settings.restoredKeys) khoá cài đặt, "
            + "\(config.tocRules) quy tắc mục lục, \(config.searchEngines) công cụ tra cứu"
        )
        report(BackupProgress(phase: .finished))

        return Outcome(
            library: library,
            chapters: chapters,
            covers: covers,
            dictionaries: dictionaries,
            settings: settings,
            config: config
        )
    }

    // MARK: - Các bước

    /// Số truyện mới mỗi lần `save()` (cùng nhịp `BookTitleTranslationBackfill`).
    private static let bookBatchSize = 50

    /// Thêm truyện chưa có trên context nền của worker, `save()` theo lô — không còn giữ MainActor
    /// suốt cả danh sách. Số đếm (`insertedBooks`/`skippedBooks`/`errors`) giống hệt
    /// `BackupLibraryWriter.insertMissingBooks`, vốn vẫn là đường dự phòng từng truyện.
    private func restoreBooks(_ books: [BackupPayload.BookRecord]) async -> BackupLibraryWriter.Report {
        report(BackupProgress(phase: .restoringBooks, totalUnits: books.count))
        // Archive hợp lệ luôn có bookId khác nhau (cột `.unique`); archive lạ thì đi nguyên đường cũ.
        guard Set(books.map { $0.bookId }).count == books.count else {
            let capturedContainer = container
            return await MainActor.run {
                BackupLibraryWriter(container: capturedContainer).insertMissingBooks(books)
            }
        }

        var result = BackupLibraryWriter.Report()
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let existing = Set(((try? context.fetch(FetchDescriptor<Book>())) ?? []).map { $0.bookId })
        var batch: [BackupPayload.BookRecord] = []
        for (index, record) in books.enumerated() {
            if existing.contains(record.bookId) {
                result.skippedBooks += 1
            } else {
                batch.append(record)
            }
            let isLast = index == books.count - 1
            guard batch.count >= Self.bookBatchSize || (isLast && !batch.isEmpty) else { continue }
            result.merge(await insertBookBatch(batch, context: context))
            batch.removeAll(keepingCapacity: true)
            report(BackupProgress(phase: .restoringBooks, completedUnits: index + 1, totalUnits: books.count))
        }
        return result
    }

    /// Một lô ghi lỗi thì context đã `rollback()`; chạy lại đúng lô đó qua đường từng truyện trên
    /// MainActor để lỗi vẫn được báo theo truyện như trước.
    private func insertBookBatch(
        _ batch: [BackupPayload.BookRecord],
        context: ModelContext
    ) async -> BackupLibraryWriter.Report {
        let items = batch.map { record in
            (
                command: BackupLibraryWriter.shelfCommand(for: record),
                isPinned: record.isPinned == true && record.isOnShelf
            )
        }
        switch BookTransactionCoordinator.addBooksFromBackup(items, in: context) {
        case .success:
            var outcome = BackupLibraryWriter.Report()
            outcome.insertedBooks = batch.count
            return outcome
        case .failure(let error):
            AppLogger.shared.log(
                "⚠️ [Restore] Ghi lô \(batch.count) truyện thất bại (\(error.localizedDescription)) — chạy lại từng truyện"
            )
            let capturedContainer = container
            return await MainActor.run {
                BackupLibraryWriter(container: capturedContainer).insertMissingBooks(batch)
            }
        }
    }

    private func restoreExtensionsAndRepositories() async -> BackupLibraryWriter.Report {
        var outcome = BackupLibraryWriter.Report()
        let repositories = decode([BackupPayload.RepositoryRecord].self, entry: BackupPaths.repositories) ?? []
        let extensions = decode([BackupPayload.ExtensionRecord].self, entry: BackupPaths.extensions) ?? []

        report(BackupProgress(phase: .restoringRepositories, totalUnits: repositories.count))
        let existingVersions = BackupLibraryWriter.existingExtensionVersions()

        report(BackupProgress(phase: .restoringExtensions, totalUnits: extensions.count))
        let installed = BackupExtensionInstaller.install(
            from: prepared.directory,
            records: extensions,
            existingVersions: existingVersions
        )
        outcome.errors.append(contentsOf: installed.errors)

        // Kho **trước** tiện ích: coordinator chỉ nhận `repositoryUrl` của kho đã tồn tại.
        let commands = installed.commands
        let previouslyInstalled = Set(existingVersions.keys)
        let capturedContainer = container
        let batch = await MainActor.run { () -> BackupLibraryWriter.Report in
            let writer = BackupLibraryWriter(container: capturedContainer)
            var result = writer.insertMissingRepositories(repositories)
            result.merge(writer.upsertExtensions(commands))
            let newlyInstalled = Set(ExtensionLibraryRepository.shared.installed.map(\.packageId))
                .subtracting(previouslyInstalled)
            result.merge(writer.restorePins(extensions, newlyInstalled: newlyInstalled))
            result.merge(writer.restoreHistoryPreferences(extensions))
            // Danh sách nguồn Legado đọc lại từ thư mục vừa khôi phục (trên nền).
            LegadoSourceRepository.shared.reload()
            return result
        }
        outcome.merge(batch)
        outcome.merge(restoreLocalStorage())
        return outcome
    }

    /// `localStorage` (`library/extension_local_storage.json`) — chỉ cho tiện ích **đang cài** sau bước trên và
    /// chỉ namespace máy này chưa có: dữ liệu trên máy (token đăng nhập…) thường mới hơn bản sao lưu. Archive cũ
    /// không có entry ⇒ bỏ qua. Không log giá trị.
    private func restoreLocalStorage() -> BackupLibraryWriter.Report {
        var outcome = BackupLibraryWriter.Report()
        guard let stored = decode([String: [String: String]].self, entry: BackupPaths.extensionLocalStorage),
              !stored.isEmpty
        else { return outcome }

        let installedIds = Set(ExtensionLibraryRepository.installedSnapshot().map(\.packageId))
        let store = ExtensionLocalStorageStore.shared
        let current = store.snapshot()
        let incoming = stored.filter { entry in
            installedIds.contains(entry.key) && !entry.value.isEmpty && (current[entry.key]?.isEmpty ?? true)
        }
        guard !incoming.isEmpty else { return outcome }

        store.merge(incoming)
        if store.flush() {
            outcome.restoredLocalStorageNamespaces = incoming.count
        } else {
            outcome.errors.append("localStorage tiện ích: không ghi được file (sẽ thử lại ở lần ghi sau)")
        }
        return outcome
    }

    private func restoreChapters(
        books: [BackupPayload.BookRecord],
        library: inout BackupLibraryWriter.Report,
        chapters: inout BackupChapterRestorer.Outcome
    ) async {
        var slugByBookId: [String: String] = [:]
        for (slug, bookId) in prepared.bookIdBySlug { slugByBookId[bookId] = slug }
        let capturedContainer = container

        for (index, book) in books.enumerated() {
            report(BackupProgress(
                phase: .restoringChapters,
                completedUnits: index,
                totalUnits: books.count,
                detail: book.title
            ))
            guard let slug = slugByBookId[book.bookId],
                  let records = decode([BackupPayload.ChapterRecord].self, entry: BackupPaths.chapters(slug: slug)),
                  !records.isEmpty
            else { continue }

            // Đối xứng với chiều sao lưu: nội dung của truyện local/TXT phải được phục hồi kể cả khi
            // người dùng không chọn nhóm nội dung. `stagedURL` trả `nil` nếu archive không chứa
            // `content/<slug>.bin`, nên file cũ (tạo trước thay đổi này) vẫn an toàn.
            let wantsContent = options.scopes.contains(.content) || book.isLocalBook
            let contentURL = wantsContent
                ? BackupZipArchive.stagedURL(entryName: BackupPaths.content(slug: slug), in: prepared.directory)
                : nil

            let outcome = await BackupChapterRestorer.restore(
                bookId: book.bookId,
                title: book.title,
                records: records,
                contentFileURL: contentURL
            )
            chapters.merge(outcome)

            guard ChapterStoreConfiguration.enableSwiftDataTOCWrite else { continue }
            let bookId = book.bookId
            let keepsCacheMetadata = outcome.keptOffsets
            let mirrored = await MainActor.run {
                BackupLibraryWriter(container: capturedContainer).mirrorChapters(
                    bookId: bookId,
                    records: records,
                    keepsCacheMetadata: keepsCacheMetadata
                )
            }
            library.merge(mirrored)
        }
    }

    private func reloadDictionariesIfNeeded(_ dictionaries: BackupDictionaryRestorer.Report) async {
        let touched = dictionaries.customFiles + dictionaries.bookFiles + dictionaries.sharedFiles
        guard touched > 0 else { return }
        do {
            try await TranslationManager.shared.loadAllDictionaries()
        } catch {
            AppLogger.shared.log("⚠️ [Restore] Nạp lại từ điển thất bại: \(error.localizedDescription)")
        }
        TranslationManager.shared.notifyDictionariesDidUpdate()
    }

    private func decode<T: Decodable>(_ type: T.Type, entry: String) -> T? {
        guard let data = BackupZipArchive.readStaged(entryName: entry, in: prepared.directory) else { return nil }
        return try? BackupPayload.makeDecoder().decode(T.self, from: data)
    }
}
