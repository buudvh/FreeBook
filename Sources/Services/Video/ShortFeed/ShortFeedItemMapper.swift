import Foundation

/// Item danh sách / khám phá ⇒ trang feed (`ShortFeedEntry`), theo hợp đồng "Short video feed":
/// - Chỉ item `type: "short"` (so không phân biệt hoa thường, bỏ khoảng trắng); item khác bị bỏ qua.
/// - Item có link chi tiết rỗng bị bỏ. Khám phá: không action ⇒ `link`; action `detail` ⇒ `input` (rỗng ⇒ `link`); action
///   khác (`list`, `explore`…) ⇒ bỏ — cùng luật với `ExploreRenderContext.detailUrl` (View, không gọi được từ đây).
/// - Khoá bỏ trùng = link chi tiết **đã resolve** theo host như lúc `detail` sẽ gọi (`key`): host của item, rỗng ⇒
///   `source` của tiện ích. Trùng khoá ⇒ giữ mục xuất hiện trước.
enum ShortFeedItemMapper {
    static func isShort(_ type: String) -> Bool {
        type.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "short"
    }

    /// Khoá bỏ trùng của một link chi tiết. `sourceHost` = `source` của tiện ích (tra một lần mỗi lượt map).
    static func key(link: String, host: String, sourceHost: String?) -> String {
        ExtensionURLFormatter.cleanAndResolve(link, host: ExtensionHostResolver.nonEmpty(host) ?? sourceHost)
    }

    static func sourceHost(packageId: String) -> String? {
        ExtensionHostResolver.sourceUrl(packageId: packageId)
    }

    // MARK: - Danh sách (`ExtensionItemResult`)

    /// Mọi item `short` có link của một trang danh sách / tìm kiếm, đúng thứ tự, đã bỏ trùng trong trang.
    static func entries(from items: [ExtensionItemResult], packageId: String) -> [ShortFeedEntry] {
        let host = sourceHost(packageId: packageId)
        return unique(items.compactMap { entry(from: $0, sourceHost: host) })
    }

    static func entry(from item: ExtensionItemResult, sourceHost: String?) -> ShortFeedEntry? {
        guard isShort(item.type), let link = ExtensionHostResolver.nonEmpty(item.link) else { return nil }
        return makeEntry(
            link: item.link,
            trimmedLink: link,
            name: item.name,
            cover: item.cover,
            description: item.description,
            author: item.author,
            host: item.host,
            sourceHost: sourceHost
        )
    }

    // MARK: - Khám phá (`ExploreItem`)

    static func entries(from items: [ExploreItem], packageId: String) -> [ShortFeedEntry] {
        let host = sourceHost(packageId: packageId)
        return unique(items.compactMap { entry(from: $0, sourceHost: host) })
    }

    static func entry(from item: ExploreItem, sourceHost: String?) -> ShortFeedEntry? {
        guard isShort(item.type), let url = detailUrl(of: item), let trimmed = ExtensionHostResolver.nonEmpty(url) else {
            return nil
        }
        return makeEntry(
            link: url,
            trimmedLink: trimmed,
            name: item.name,
            cover: item.cover,
            description: item.description,
            author: item.author,
            host: item.host,
            sourceHost: sourceHost
        )
    }

    /// Link chi tiết khi chạm item khám phá — chép luật `ExploreRenderContext.detailUrl` (hợp đồng: link mặc định hoặc
    /// action `detail` tường minh).
    static func detailUrl(of item: ExploreItem) -> String? {
        let url: String
        if let action = item.action {
            guard action.kind == .detail else { return nil }
            url = action.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? item.link : action.input
        } else {
            url = item.link
        }
        return url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : url
    }

    // MARK: - Bỏ trùng

    /// Giữ thứ tự, bỏ mục có khoá đã gặp (trong mảng hoặc trong `known`).
    static func unique(_ entries: [ShortFeedEntry], excluding known: Set<String> = []) -> [ShortFeedEntry] {
        var seen = known
        var result: [ShortFeedEntry] = []
        result.reserveCapacity(entries.count)
        for entry in entries where seen.insert(entry.id).inserted {
            result.append(entry)
        }
        return result
    }

    // MARK: - Dựng

    /// `link` giữ **nguyên văn** cho `detail` / `toc` (khoá nhận diện sách); chỉ khoá bỏ trùng dùng bản resolve.
    private static func makeEntry(
        link: String,
        trimmedLink: String,
        name: String,
        cover: String,
        description: String,
        author: String,
        host: String,
        sourceHost: String?
    ) -> ShortFeedEntry {
        let referer = ExtensionHostResolver.nonEmpty(host) ?? sourceHost ?? ""
        return ShortFeedEntry(
            id: key(link: trimmedLink, host: host, sourceHost: sourceHost),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            cover: cover,
            description: description.trimmingCharacters(in: .whitespacesAndNewlines),
            author: author.trimmingCharacters(in: .whitespacesAndNewlines),
            coverReferer: referer,
            target: .item(detailUrl: link, host: host)
        )
    }
}
