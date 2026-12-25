import Foundation

/// Công cụ dùng tiện ích của **truyện đang đọc**: tải chương, cập nhật mục lục, xem thông tin truyện trên nguồn.
extension AIBookToolbox {
    private static let detailDeadline: UInt64 = 45
    private static let tocDeadline: UInt64 = 120
    private static let maxComments = 20

    // MARK: - Tải chương

    /// Người đọc nhờ tải. Chỉ tải, không trả nội dung: chương phía sau vẫn bị `AIReadingScope` chặn đọc.
    func downloadChapters(_ arguments: AIJSONValue, progress: @Sendable (String) -> Void) async -> Result {
        guard let from = arguments["from"]?.intValue, from > 0 else { return .failure("Thiếu số chương bắt đầu.") }
        let first = min(from, arguments["to"]?.intValue ?? from)
        let last = max(from, arguments["to"]?.intValue ?? from)
        guard first > 0 else { return .failure("Số chương phải từ 1.") }
        do {
            _ = try AICurrentBookSource.load(bookId: bookId)
            let total = try await ChapterStore.shared.countChapters(bookId: bookId)
            guard first <= total else {
                return .failure("Mục lục trên máy chỉ có \(total) chương. Thử update_toc xem nguồn có chương mới không.")
            }
            let missing = try await AIChapterDownloader.missingChapters(bookId: bookId, first: first - 1, last: last - 1)
            guard !missing.isEmpty else {
                return Result(output: "Các chương này đã có sẵn trên máy.", detail: "đã có sẵn")
            }
            guard writesDirectly else {
                let isQueued = missing.count > AIChapterDownloader.immediateLimit
                let range = first == last ? "chương \(first)" : "chương \(first) đến \(min(last, total))"
                var action = AIHarnessAction(
                    type: .downloadChapters,
                    title: "Tải \(range)",
                    detail: "\(missing.count) chương chưa có trên máy." + (isQueued ? " Tải bằng hàng đợi của app." : ""),
                    payload: ["first": "\(first - 1)", "last": "\(last - 1)"]
                )
                action.payload[AIHarnessAction.approvalNoteKey] = approvalNote
                return Result(
                    output: "Đã hiện thẻ chờ người đọc duyệt: \(action.title). Chưa tải.", detail: "chờ duyệt", action: action
                )
            }
            let summary = try await AIChapterDownloader.download(
                bookId: bookId, first: first - 1, last: last - 1, progress: progress
            )
            return Result(output: summary, detail: summary)
        } catch {
            return .failure(error.localizedDescription)
        }
    }

    /// Chương cần đọc mà chưa có trên máy: tự tải, tối đa `AISourceSession.maxAutoDownloads` chương mỗi câu hỏi. Nơi gọi đã
    /// kiểm `scope`.
    func autoDownload(chapterIndex: Int, progress: @Sendable (String) -> Void) async throws -> String {
        let source = try AICurrentBookSource.load(bookId: bookId)
        guard let chapter = try await ChapterStore.shared.fetchOrderedTOC(bookId: bookId)
            .first(where: { $0.index == chapterIndex }) else {
            throw AISourceError("Mục lục trên máy không có chương \(chapterIndex + 1).")
        }
        guard !chapter.isSection, !chapter.url.isEmpty else { throw AISourceError("Dòng này không phải chương đọc được.") }
        guard sources.takeAutoDownload() else {
            throw AISourceError("Đã tự tải đủ \(AISourceSession.maxAutoDownloads) chương cho câu hỏi này.")
        }
        progress("chưa có trên máy, đang tải")
        let raw = try await AIChapterDownloader.fetch(chapter, of: source)
        // Ghi xong mới trả lời, để tìm trong truyện thấy ngay chương vừa tải.
        _ = await ChapterContentRepository.shared.flush(bookId: bookId)
        return ChineseTextPipeline.normalizeChapter(raw, converts: convertsTraditional).content
    }

    // MARK: - Mục lục

    /// Lấy mục lục mới từ nguồn. App chỉ tự ghi khi nguồn **nối thêm** chương vào cuối: nguồn đổi thứ tự hoặc gỡ chương thì
    /// chỗ đang đọc / đang nghe có thể lệch, việc đó để người đọc tự làm mới trong mục lục.
    func updateTOC() async -> Result {
        do {
            let source = try AICurrentBookSource.load(bookId: bookId)
            guard sources.admit(packageId: source.ext.packageId) else { return .failure(Self.extensionLimitMessage) }
            let fetched = try await AISourceDeadline.run(seconds: Self.tocDeadline) {
                try await BookDetailLoader.shared.fetchFullTOC(
                    snapshot: source.ext, url: source.detailUrl, host: source.host, context: source.context
                ).chapters
            }
            let old = try await ChapterStore.shared.fetchOrderedTOC(bookId: bookId)
            let keepsOrder = fetched.count >= old.count && zip(old, fetched).allSatisfy { stored, new in
                stored.url.trimmingCharacters(in: .whitespacesAndNewlines)
                    == new.url.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard keepsOrder else {
                return Result(
                    output: "Nguồn có \(fetched.count) chương, máy có \(old.count) chương, nhưng nguồn đã đổi thứ tự hoặc gỡ "
                        + "chương nên app không tự cập nhật. Nhờ người đọc mở mục lục và bấm làm mới.",
                    detail: "nguồn đổi thứ tự chương, chưa cập nhật"
                )
            }
            guard fetched.count > old.count else {
                return Result(output: "Chưa có chương mới. Nguồn có \(fetched.count) chương.", detail: "chưa có chương mới")
            }
            try Task.checkCancellation()
            guard let container = DownloadManager.shared.container else { return .failure("App chưa sẵn sàng, thử lại sau.") }
            await ChapterContentRepository.shared.configure(container: container)
            _ = try await ChapterContentRepository.shared.saveChapterList(
                bookId: bookId,
                createSnapshot: nil,
                chapters: fetched.enumerated().map { index, item in
                    ChapterMetadataSnapshot(
                        title: item.name, url: item.url, index: index, host: item.host, isSection: item.isSection
                    )
                },
                mode: .replaceFullTOC
            )
            let playingId = bookId
            await MainActor.run {
                guard TTSManager.shared.playingBookId == playingId else { return }
                TTSManager.shared.refreshChaptersQueueInBackground(bookId: playingId)
            }
            let added = fetched.count - old.count
            return Result(
                output: "Đã thêm \(added) chương mới vào mục lục: chương \(old.count + 1) đến \(fetched.count).",
                detail: "thêm \(added) chương mới"
            )
        } catch {
            return .failure(error.localizedDescription)
        }
    }

    // MARK: - Thông tin trên nguồn

    /// Thông tin truyện đang đọc, hoặc của một kết quả tìm được khi có `book`.
    func sourceInfo(_ arguments: AIJSONValue) async -> Result {
        do {
            let ext: ExtensionExecutionSnapshot
            let url: String
            let host: String?
            let context: SourceRuntimeContext?
            if let id = arguments["book"]?.stringValue, !id.isEmpty {
                let (item, installed) = try requireItem(id)
                guard ![ExtensionFilterGroups.forumGroup, ExtensionFilterGroups.newsGroup, ExtensionFilterGroups.nameGroup]
                    .contains(item.group) else { return .failure("Kết quả này không phải truyện, phim hay âm thanh.") }
                ext = ExtensionExecutionSnapshot(installed)
                url = item.link
                host = ExtensionHostResolver.nonEmpty(item.host) ?? ExtensionHostResolver.nonEmpty(installed.sourceUrl)
                context = nil
            } else {
                let source = try AICurrentBookSource.load(bookId: bookId)
                ext = source.ext
                url = source.detailUrl
                host = source.host
                context = source.context
            }
            guard sources.admit(packageId: ext.packageId) else { return .failure(Self.extensionLimitMessage) }
            // Không qua `BookDetailLoader.fetchDetail`: hàm đó ghi dấu phim ngắn theo truyện, ở đây chỉ xem.
            let detail = try await AISourceDeadline.run(seconds: Self.detailDeadline) {
                try await SourceRuntime.shared.detail(
                    localPath: ext.localPath, downloadUrl: ext.downloadUrl, url: url, host: host,
                    configJson: ext.configJson, context: context
                )
            }
            var lines = [
                "Nguồn: \(ext.name)", "Tên: \(detail.name)", "Tác giả: \(detail.author)",
                "Thông tin: \(detail.detail.cleanHTML().prefix(600))",
                "Thể loại: \(detail.genres.map(\.title).prefix(15).joined(separator: ", "))",
                "Giới thiệu: \(detail.description.cleanHTML().prefix(3000))"
            ]
            if arguments["comments"]?.boolValue == true {
                lines.append(await comments(of: detail, ext: ext))
            }
            return Result(output: lines.joined(separator: "\n"), detail: ext.name)
        } catch {
            return .failure(error.localizedDescription)
        }
    }

    private func comments(of detail: NovelDetailResult, ext: ExtensionExecutionSnapshot) async -> String {
        guard let feed = detail.comments.first else { return "Bình luận: tiện ích này không hỗ trợ." }
        do {
            let list = try await AISourceDeadline.run(seconds: Self.detailDeadline) {
                try await SourceRuntime.shared.executeCustomScript(
                    localPath: ext.localPath, downloadUrl: ext.downloadUrl, scriptFileName: feed.script,
                    input: feed.input, page: 1, pageUrl: nil, configJson: ext.configJson
                ).results
            }
            guard !list.isEmpty else { return "Bình luận: chưa có." }
            let rows = list.prefix(Self.maxComments).map { item in
                let text = item.content.isEmpty ? item.description : item.content
                return "- \(item.name): \(text.cleanHTML().prefix(400))"
            }
            return "Bình luận trên nguồn (có thể lộ chuyện phía sau, đừng kể phần đó):\n" + rows.joined(separator: "\n")
        } catch {
            return "Bình luận: không lấy được (\(error.localizedDescription))."
        }
    }
}
