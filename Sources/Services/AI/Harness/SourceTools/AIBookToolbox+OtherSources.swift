import Foundation

/// Công cụ dùng **mọi tiện ích đã cài**: liệt kê, tìm, đọc chương của một kết quả. Chương đọc ở đây chỉ để trả lời, không
/// ghi vào truyện của người đọc.
extension AIBookToolbox {
    static let extensionLimitMessage =
        "Đã dùng đủ \(AISourceSession.maxExtensions) tiện ích cho câu hỏi này. Trả lời bằng kết quả đang có."
    private static let searchDeadline: UInt64 = 30
    private static let maxResultsPerExtension = 8

    /// Tiện ích của truyện đang đọc (kể cả khi truyện nhập từ file ⇒ `nil`).
    private var currentPackageId: String? {
        (try? AICurrentBookSource.load(bookId: bookId))?.ext.packageId
    }

    func listExtensions(_ arguments: AIJSONValue) -> Result {
        let group = arguments["type"]?.stringValue
        let current = currentPackageId
        let list = AISourceCatalog.available(group: group, session: sources, currentPackageId: current)
        guard !list.isEmpty else { return Result(output: "Không có tiện ích loại này trong máy.", detail: "không có") }
        let rows = list.prefix(80).map { ext in
            let label = ExtensionFilterGroups.typeGroupLabel(AISourceCatalog.group(of: ext))
            return "- \(ext.name) | \(label) | \(ext.locale)\(ext.packageId == current ? " | nguồn của truyện đang đọc" : "")"
        }
        return Result(
            output: rows.joined(separator: "\n") + "\nTiện ích NSFW bị ẩn: chỉ dùng khi người đọc tự gọi đúng tên.",
            detail: "\(list.count) tiện ích"
        )
    }

    func searchExtensions(_ arguments: AIJSONValue) async -> Result {
        let query = (arguments["query"]?.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return .failure("Thiếu tên cần tìm.") }
        let names = (arguments["extensions"]?.arrayValue ?? []).compactMap(\.stringValue)
        let group = arguments["type"]?.stringValue
        let current = currentPackageId

        var targets: [Extension]
        if names.isEmpty {
            let list = AISourceCatalog.available(
                group: group ?? ExtensionFilterGroups.novelGroup, session: sources, currentPackageId: current
            )
            // Tiện ích của truyện đang đọc luôn được hỏi trước.
            targets = list.filter { $0.packageId == current } + list.filter { $0.packageId != current }
        } else {
            let list = AISourceCatalog.available(group: nil, session: sources, currentPackageId: current)
            targets = names.compactMap { AISourceCatalog.named($0, in: list) }
        }
        targets = targets.filter(AISourceCatalog.canSearch)
        guard !targets.isEmpty else {
            return .failure("Không có tiện ích nào hợp. Xem list_extensions; tiện ích NSFW chỉ dùng khi người đọc gọi đúng tên.")
        }
        var seen = Set<String>()
        targets = targets.filter { seen.insert($0.packageId).inserted && sources.admit(packageId: $0.packageId) }
        guard !targets.isEmpty else { return .failure(Self.extensionLimitMessage) }

        let outcomes = await withTaskGroup(of: (Int, SearchOutcome).self) { group in
            for (order, ext) in targets.enumerated() {
                group.addTask { (order, await Self.search(query, in: ext)) }
            }
            var all: [(Int, SearchOutcome)] = []
            for await outcome in group { all.append(outcome) }
            return all.sorted { $0.0 < $1.0 }.map(\.1)
        }
        let items = outcomes.flatMap(\.items)
        sources.remember(items)
        let foundIn = zip(targets, outcomes).filter { !$0.1.items.isEmpty }.map(\.0.name).joined(separator: ", ")
        var result = Result(
            output: outcomes.map(\.text).joined(separator: "\n"),
            detail: items.isEmpty ? "không thấy" : "\(items.count) kết quả ở \(foundIn)"
        )
        result.items = items
        result.isFailure = outcomes.allSatisfy(\.isFailure)
        return result
    }

    private struct SearchOutcome: Sendable {
        var text: String
        var items: [AISourceItem] = []
        var isFailure = false
    }

    private static func search(_ query: String, in ext: Extension) async -> SearchOutcome {
        do {
            let snapshot = ExtensionExecutionSnapshot(ext)
            let found = try await AISourceDeadline.run(seconds: searchDeadline) {
                try await SourceRuntime.shared.searchPage(
                    localPath: snapshot.localPath, downloadUrl: snapshot.downloadUrl, query: query, page: 1,
                    pageToken: nil, configJson: snapshot.configJson
                ).results
            }.filter { !$0.link.isEmpty }.prefix(maxResultsPerExtension)
            guard !found.isEmpty else { return SearchOutcome(text: "[\(ext.name)] Không thấy.") }
            let extensionGroup = AISourceCatalog.group(of: ext)
            var rows: [String] = []
            var items: [AISourceItem] = []
            for result in found {
                let group = ExtensionContentKind.itemKind(result.type)?.rawValue ?? extensionGroup
                let item = AISourceItem(result: result, packageId: ext.packageId, sourceName: ext.name, group: group)
                items.append(item)
                let summary = result.description.cleanHTML().replacingOccurrences(of: "\n", with: " ").prefix(120)
                rows.append("- id=\(item.id) | \(item.name) | \(item.author) | \(summary)")
            }
            let label = ExtensionFilterGroups.typeGroupLabel(extensionGroup)
            return SearchOutcome(text: "[\(ext.name), \(label)]\n" + rows.joined(separator: "\n"), items: items)
        } catch {
            return SearchOutcome(text: "[\(ext.name)] Lỗi: \(error.localizedDescription.prefix(200))", isFailure: true)
        }
    }

    /// Kết quả đã tìm được và tiện ích của nó, còn cài và được phép dùng.
    func requireItem(_ id: String) throws -> (AISourceItem, Extension) {
        guard let item = sources.item(id) else { throw AISourceError("Không có kết quả mang id \(id), tìm lại bằng search_extensions.") }
        guard let ext = ExtensionLibraryRepository.snapshot(packageId: item.packageId), !ext.localPath.isEmpty else {
            throw AISourceError("Tiện ích \(item.sourceName) không còn trong máy.")
        }
        guard AISourceCatalog.isAllowed(ext, session: sources, currentPackageId: currentPackageId) else {
            throw AISourceError("Tiện ích NSFW chỉ dùng khi người đọc gọi đúng tên.")
        }
        return (item, ext)
    }

    /// Đọc tạm một chương của truyện chữ ở tiện ích khác; bỏ trống `chapter` thì xem mục lục. Vẫn theo `scope`: bản ở nguồn
    /// khác có thể là chính truyện đang đọc.
    func readSourceBook(_ arguments: AIJSONValue) async -> Result {
        do {
            let (item, installed) = try requireItem(arguments["book"]?.stringValue ?? "")
            guard item.group == ExtensionFilterGroups.novelGroup else {
                return .failure("Chỉ đọc được truyện chữ. Đưa link cho người đọc tự mở.")
            }
            let number = arguments["chapter"]?.intValue
            if let number, !scope.allows(number - 1) { return .failure(blockedMessage(number)) }
            guard sources.admit(packageId: item.packageId) else { return .failure(Self.extensionLimitMessage) }
            let ext = ExtensionExecutionSnapshot(installed)
            let host = ExtensionHostResolver.nonEmpty(item.host) ?? ExtensionHostResolver.nonEmpty(installed.sourceUrl)
            let context = SourceRuntimeContext(bookUrl: item.link, bookName: item.name, bookAuthor: item.author)
            let chapters: [ChapterResult]
            if let cached = sources.cachedChapters(of: item.id) {
                chapters = cached
            } else {
                chapters = try await AISourceDeadline.run(seconds: 120) {
                    try await BookDetailLoader.shared.fetchFullTOC(
                        snapshot: ext, url: item.link, host: host, context: context
                    ).chapters
                }
                sources.cache(chapters, of: item.id)
            }
            guard let number else { return sourceTOC(chapters, item: item, from: arguments["from"]?.intValue) }
            guard chapters.indices.contains(number - 1) else {
                return .failure("Bản ở \(item.sourceName) chỉ có \(chapters.count) chương.")
            }
            let chapter = chapters[number - 1]
            let raw = try await AISourceDeadline.run(seconds: 45) {
                try await SourceRuntime.shared.chap(
                    localPath: ext.localPath, downloadUrl: ext.downloadUrl, url: chapter.url,
                    host: ExtensionHostResolver.chapterHost(chapterHost: chapter.host, bookHost: host, packageId: ext.packageId),
                    configJson: ext.configJson, context: context
                )
            }
            let text = ChineseTextPipeline.normalizeChapter(raw.cleanHTML(), converts: convertsTraditional).content
            guard !text.isEmpty else { return .failure("Chương này ở \(item.sourceName) trống.") }
            return Self.partResult(
                text, part: arguments["part"]?.intValue,
                header: "\(item.sourceName), chương \(number): \(chapter.name)\n"
                    + "Số chương giữa các nguồn có thể lệch nhau, so tên chương trước khi dùng."
            )
        } catch {
            return .failure(error.localizedDescription)
        }
    }

    private func sourceTOC(_ chapters: [ChapterResult], item: AISourceItem, from: Int?) -> Result {
        let first = max(0, from.map { $0 - 1 } ?? scope.currentChapterIndex - 20)
        let rows = chapters.enumerated()
            .filter { $0.offset >= first && scope.allows($0.offset) }
            .prefix(50)
            .map { "\($0.offset + 1). \($0.element.name)" }
        let header = "\(item.name) ở \(item.sourceName) có \(chapters.count) chương. Tên các chương sau vị trí đọc bị ẩn."
        return Result(output: ([header] + rows).joined(separator: "\n"), detail: "\(chapters.count) chương")
    }
}
