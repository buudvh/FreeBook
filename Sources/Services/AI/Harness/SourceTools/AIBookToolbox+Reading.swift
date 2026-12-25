import Foundation

/// Công cụ đọc bài diễn đàn / tin tức, dịch bằng tiện ích dịch, lấy bộ name từ tiện ích name.
extension AIBookToolbox {
    private static let maxPackNames = 80
    /// Số chương đã tải gần chỗ đang đọc, dùng để lọc name có thật trong truyện.
    private static let nameCheckChapters = 20

    // MARK: - Diễn đàn, tin tức

    func readPost(_ arguments: AIJSONValue) async -> Result {
        do {
            let target = try postTarget(arguments)
            guard sources.admit(packageId: target.ext.packageId) else { return .failure(Self.extensionLimitMessage) }
            let ext = ExtensionExecutionSnapshot(target.ext)
            if target.group == ExtensionFilterGroups.newsGroup {
                let article = try await AISourceDeadline.run(seconds: 45) {
                    try await ExtensionManager.shared.newsArticle(
                        localPath: ext.localPath, downloadUrl: ext.downloadUrl, configJson: ext.configJson, url: target.link
                    )
                }
                let text = article.contentIsMarkdown ? article.content : article.content.cleanHTML()
                return Self.partResult(
                    text, part: arguments["part"]?.intValue,
                    header: "\(article.name)\n\(article.author) \(article.time)"
                )
            }
            let page = arguments["page"]?.stringValue ?? arguments["page"]?.intValue.map(String.init) ?? "1"
            let posts = try await AISourceDeadline.run(seconds: 45) {
                try await ExtensionManager.shared.forumPosts(
                    localPath: ext.localPath, downloadUrl: ext.downloadUrl, configJson: ext.configJson,
                    url: target.link, page: page
                )
            }
            let text = posts.posts.map { post in
                "#\(post.floor) \(post.user.name) (\(post.time)):\n"
                    + (post.contentIsMarkdown ? post.content : post.content.cleanHTML())
            }.joined(separator: "\n\n")
            let next = posts.next.map { "Còn trang sau: gọi lại với page=\($0)." } ?? "Đây là trang cuối."
            return Self.partResult(text, part: arguments["part"]?.intValue, header: next)
        } catch {
            return .failure(error.localizedDescription)
        }
    }

    /// Bài theo `id` đã tìm được, hoặc link người đọc tự dán vào câu hỏi (AI không được tự mở link lạ).
    private func postTarget(_ arguments: AIJSONValue) throws -> (ext: Extension, link: String, group: String) {
        let readable = [ExtensionFilterGroups.forumGroup, ExtensionFilterGroups.newsGroup]
        if let id = arguments["post"]?.stringValue, !id.isEmpty {
            let (item, ext) = try requireItem(id)
            guard readable.contains(item.group) else { throw AISourceError("Kết quả này không phải bài diễn đàn / tin tức.") }
            return (ext, item.link, item.group)
        }
        let link = (arguments["url"]?.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !link.isEmpty, sources.question.contains(link.lowercased()) else {
            throw AISourceError("Cần id của kết quả tìm được, hoặc link người đọc tự dán.")
        }
        let list = AISourceCatalog.available(group: nil, session: sources, currentPackageId: nil)
            .filter { readable.contains(AISourceCatalog.group(of: $0)) }
        guard let match = ExtensionUrlMatcher.matches(for: link, in: list).first else {
            throw AISourceError("Không có tiện ích diễn đàn / tin tức nào đọc được link này.")
        }
        return (match.ext, link, AISourceCatalog.group(of: match.ext))
    }

    // MARK: - Dịch

    func translateWithExtension(_ arguments: AIJSONValue) async -> Result {
        let text = String((arguments["text"]?.stringValue ?? "").prefix(3000))
        guard !text.isEmpty else { return .failure("Thiếu đoạn cần dịch.") }
        let list = AISourceCatalog.available(
            group: AISourceCatalog.translateGroup, session: sources, currentPackageId: nil
        )
        let packageId = ExtensionLibraryRepository.snapshot(packageId: bookPackageId ?? "")?.packageId
        let chosen = TranslationEngineStore.shared.resolve(bookId: bookId, packageId: packageId).selection
        let ext: Extension?
        if let name = arguments["extension"]?.stringValue, !name.isEmpty {
            ext = AISourceCatalog.named(name, in: list)
        } else {
            ext = list.first { $0.packageId == chosen.packageId } ?? list.first
        }
        guard let ext else { return .failure("Không có tiện ích dịch nào hợp trong máy.") }
        guard sources.admit(packageId: ext.packageId) else { return .failure(Self.extensionLimitMessage) }
        do {
            let languages: (from: String, to: String)
            if chosen.packageId == ext.packageId {
                languages = (chosen.from, chosen.to)
            } else {
                languages = try await TranslationExtensionCatalog.shared.options(packageId: ext.packageId).defaultLanguages
            }
            let job = TranslationExtensionRunner.Job(
                packageId: ext.packageId, bookId: bookId, from: languages.from, to: languages.to, source: .untagged
            )
            let translated = try await AISourceDeadline.run(seconds: 60) {
                try await TranslationExtensionRunner.translateText(text, job: job)
            }
            return Result(output: "[\(ext.name)]\n\(translated)", detail: ext.name)
        } catch {
            return .failure("\(ext.name): \(error.localizedDescription)")
        }
    }

    private var bookPackageId: String? {
        (try? AICurrentBookSource.load(bookId: bookId))?.ext.packageId
    }

    // MARK: - Bộ name

    /// Lấy các bộ name của một kết quả (tìm bằng `search_extensions`, loại name). Chỉ trả name chưa có trong từ điển, ưu tiên
    /// name có trong các chương gần chỗ đang đọc; ghi vẫn qua `propose_name`.
    func readNamePacks(_ arguments: AIJSONValue) async -> Result {
        do {
            let (item, installed) = try requireItem(arguments["pack"]?.stringValue ?? "")
            guard item.group == ExtensionFilterGroups.nameGroup else {
                return .failure("Tìm bằng search_extensions với type=name trước.")
            }
            guard sources.admit(packageId: item.packageId) else { return .failure(Self.extensionLimitMessage) }
            let ext = ExtensionExecutionSnapshot(installed)
            let batch = try await AISourceDeadline.run(seconds: 90) {
                try await ExtensionManager.shared.namePacks(
                    localPath: ext.localPath, downloadUrl: ext.downloadUrl, url: item.link, configJson: ext.configJson
                )
            }
            let rules = NameSourceFilterSettingsStore.enabledRules()
            let blocked = LocalNameFilterBookBlocklistStore.effectiveTerms(bookId: bookId)
            var seen = Set<String>()
            let names = batch.packs.filter { !$0.hasError }
                .flatMap { NameSourceLineFilter.build(content: $0.content, rules: rules, blocked: blocked).names }
                .filter { $0.localStrike == nil && seen.insert($0.original).inserted }
            guard !names.isEmpty else { return .failure("Tiện ích không có bộ name dùng được cho truyện này.") }
            let lookup = AIBookDataInspector.shared.nameLookupContext(bookId: bookId)
            let new = names.filter { lookup.nameMeaning($0.original) != $0.suggestedMeaning }
            let text = await nearbyText()
            let inBook = new.filter { text.contains($0.original) }
            let rows = inBook.prefix(Self.maxPackNames).map { name in
                let current = lookup.nameMeaning(name.original).map { " (app đang dịch: \($0))" } ?? ""
                return "\(name.original) = \(name.suggestedMeaning)\(current)"
            }
            let header = "Bộ name có \(names.count) tên, \(new.count) tên khác hoặc chưa có trong từ điển, "
                + "\(inBook.count) tên trong số đó có ở các chương đã tải gần chỗ đang đọc."
            return Result(
                output: ([header] + rows).joined(separator: "\n"),
                detail: "\(inBook.count) tên mới có trong truyện"
            )
        } catch {
            return .failure(error.localizedDescription)
        }
    }

    private func nearbyText() async -> String {
        guard let toc = try? await ChapterStore.shared.fetchOrderedTOC(bookId: bookId) else { return "" }
        var texts: [String] = []
        let nearest = toc.filter(\.isCached)
            .sorted { abs($0.index - currentChapterIndex) < abs($1.index - currentChapterIndex) }
            .prefix(Self.nameCheckChapters)
        for chapter in nearest {
            guard !Task.isCancelled else { break }
            if let text = await AIBookDataInspector.shared.readRawChapterContent(
                bookId: bookId, snapshot: chapter, convertsTraditional: convertsTraditional
            ) { texts.append(text) }
        }
        return texts.joined(separator: "\n")
    }
}
