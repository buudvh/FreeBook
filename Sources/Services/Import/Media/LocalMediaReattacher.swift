import Foundation

/// "Chọn lại file" cho phim / truyện tranh nhập từ máy mà file đã mất: gắn file mới vào **đúng** mục cũ, giữ tên, bìa và chỗ
/// đang xem dở. `prepare` chỉ ghép file với tập; tên lẫn dung lượng đều khác bản cũ ⇒ `isCertain == false`, màn hình hỏi lại.
enum LocalMediaReattacher {
    struct Request: Identifiable, Sendable {
        let id = UUID()
        let bookId: String
        let title: String
        let kind: ExtensionContentKind
        /// Tập người dùng đang chọn; `nil` = mọi tập đang thiếu.
        var episodeIndex: Int?
        /// Dung lượng cũ theo tập, biết được khi file từng lên Drive.
        var knownBytes: [Int: Int64] = [:]
    }

    struct Match: Sendable {
        let file: URL
        let fileName: String
        let episodeIndex: Int
        let episodeTitle: String
    }

    struct Prepared: Sendable {
        enum Content: Sendable {
            case video([Match])
            case comic(LocalComicImportPlan)
        }

        let request: Request
        let content: Content
        let workDirectory: URL
        let isCertain: Bool

        /// Câu hỏi khi không chắc file đúng.
        var question: String {
            switch content {
            case .video(let matches):
                guard matches.count == 1, let match = matches.first else {
                    return "Có file khác tên và dung lượng cũ. Gắn \(matches.count) file vào phim theo thứ tự tên?"
                }
                return "File “\(match.fileName)” khác tên và dung lượng cũ. Vẫn gắn vào “\(match.episodeTitle)”?"
            case .comic(let plan):
                return "File “\(plan.fileName)” khác bản cũ (\(plan.chapters.count) chương). Vẫn gắn vào “\(request.title)”?"
            }
        }
    }

    enum Failure: LocalizedError {
        case notVideo
        case notComic
        case noTargetEpisode

        var errorDescription: String? {
            switch self {
            case .notVideo: return "Hãy chọn file MP4, MOV hoặc M4V"
            case .notComic: return "Hãy chọn một file CBZ hoặc ZIP chứa ảnh"
            case .noTargetEpisode: return "Phim này không còn tập nào thiếu file"
            }
        }
    }

    // MARK: - Chuẩn bị

    static func prepare(pickedURLs: [URL], request: Request) async throws -> Prepared {
        do {
            return request.kind == .comic
                ? try await prepareComic(pickedURLs, request: request)
                : try await prepareVideo(pickedURLs, request: request)
        } catch {
            LocalMediaImportRoute.discardPickedCopies(pickedURLs)
            throw error
        }
    }

    private static func prepareComic(_ urls: [URL], request: Request) async throws -> Prepared {
        guard urls.count == 1, let file = urls.first,
              LocalMediaImportRoute.comicExtensions.contains(file.pathExtension.lowercased()) else { throw Failure.notComic }
        let plan: LocalComicImportPlan
        switch try LocalMediaArchiveImporter.prepare(pickedURL: file) {
        case .comic(let comic):
            plan = comic
        case .video(let video):
            LocalMediaImportWorkspace.discard(video.workDirectory)
            throw Failure.notComic
        }
        let chapters = try await ChapterStore.shared.fetchOrderedTOC(bookId: request.bookId)
        let isCertain = chapters.count == plan.chapters.count
            && zip(chapters, plan.chapters).allSatisfy { $0.title == $1.title }
            && (chapters.count > 1 || sameName(plan.defaultTitle, request.title))
        return Prepared(request: request, content: .comic(plan), workDirectory: plan.workDirectory, isCertain: isCertain)
    }

    private static func prepareVideo(_ urls: [URL], request: Request) async throws -> Prepared {
        guard !urls.isEmpty,
              urls.allSatisfy({ LocalMediaImportRoute.videoExtensions.contains($0.pathExtension.lowercased()) }) else {
            throw Failure.notVideo
        }
        let downloaded = VideoOfflineStore.downloadedEpisodeIndexes(bookId: request.bookId)
        var open = try await ChapterStore.shared.fetchOrderedTOC(bookId: request.bookId)
            .filter { !$0.isSection && !downloaded.contains($0.index) }
        guard !open.isEmpty else { throw Failure.noTargetEpisode }

        var files = urls.sorted { LocalMediaImportRoute.naturalLess($0.lastPathComponent, $1.lastPathComponent) }
        var pairs: [(file: URL, chapter: StoredChapterSnapshot)] = []
        func take(where matches: (URL, StoredChapterSnapshot) -> Bool) {
            files.removeAll { file in
                guard let position = open.firstIndex(where: { matches(file, $0) }) else { return false }
                pairs.append((file, open.remove(at: position)))
                return true
            }
        }
        take { sameName($0.deletingPathExtension().lastPathComponent, $1.title) }
        take { request.knownBytes[$1.index] == LocalMediaImportWorkspace.fileSize($0) }
        let isCertain = files.isEmpty
        if files.count == 1, let index = request.episodeIndex { take { $1.index == index } }
        take { _, _ in true }
        guard !pairs.isEmpty else { throw Failure.noTargetEpisode }

        let workDirectory = try LocalMediaImportWorkspace.make()
        do {
            let matches = try pairs.map { file, chapter in
                Match(
                    file: try LocalMediaImportWorkspace.adopt(
                        file, into: workDirectory, as: "\(chapter.index).\(file.pathExtension.lowercased())"
                    ),
                    fileName: file.lastPathComponent,
                    episodeIndex: chapter.index,
                    episodeTitle: chapter.title
                )
            }
            // Chọn dư file ⇒ bỏ bản chép của file không có tập để gắn.
            LocalMediaImportRoute.discardPickedCopies(files)
            return Prepared(request: request, content: .video(matches), workDirectory: workDirectory, isCertain: isCertain)
        } catch {
            LocalMediaImportWorkspace.discard(workDirectory)
            throw error
        }
    }

    private static func sameName(_ lhs: String, _ rhs: String) -> Bool {
        lhs.precomposedStringWithCanonicalMapping.trimmingCharacters(in: .whitespacesAndNewlines)
            .caseInsensitiveCompare(rhs.precomposedStringWithCanonicalMapping.trimmingCharacters(in: .whitespacesAndNewlines))
            == .orderedSame
    }

    // MARK: - Ghi

    /// Trả số tập / chương đã gắn.
    static func commit(_ prepared: Prepared) async throws -> Int {
        defer { discard(prepared) }
        let bookId = prepared.request.bookId
        switch prepared.content {
        case .video(let matches):
            for match in matches {
                try await LocalVideoImporter.installEpisode(
                    from: match.file, bookId: bookId, index: match.episodeIndex, title: match.episodeTitle
                )
            }
            AppLogger.shared.log("📥 [MediaImport] Gắn lại \(matches.count) file phim")
            return matches.count
        case .comic(let plan):
            // Bìa trả về bỏ qua: giữ bìa đang có.
            _ = try await LocalComicImporter.commit(plan, bookId: bookId) { _, _ in }
            AppLogger.shared.log("📥 [MediaImport] Gắn lại truyện tranh \(plan.chapters.count) chương")
            return plan.chapters.count
        }
    }

    static func discard(_ prepared: Prepared) {
        LocalMediaImportWorkspace.discard(prepared.workDirectory)
    }
}
