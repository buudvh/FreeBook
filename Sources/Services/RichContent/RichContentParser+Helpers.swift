import Foundation
import SwiftSoup

/// Hàm phụ của `RichContentParser`: chữ, thuộc tính, ảnh, URL, trích dẫn, bảng, embed.
extension RichContentParser {
    // MARK: - Chữ

    /// Gộp mọi khoảng trắng (kể cả xuống dòng của mã nguồn HTML) thành một dấu cách — như trình duyệt vẽ chữ thường.
    static func collapsed(_ text: String) -> String {
        guard text.contains(where: { $0.isWhitespace }) else { return text }
        var result = ""
        result.reserveCapacity(text.count)
        var lastWasSpace = false
        for character in text {
            if character.isWhitespace {
                if !lastWasSpace { result.append(" ") }
                lastWasSpace = true
            } else {
                result.append(character)
                lastWasSpace = false
            }
        }
        return result
    }

    /// Bỏ khoảng trắng / xuống dòng thừa hai đầu đoạn; đoạn chỉ có khoảng trắng / xuống dòng ⇒ rỗng.
    static func trimmed(_ inlines: [RichBlock.Inline]) -> [RichBlock.Inline] {
        var items = inlines
        while let first = items.first, isBlank(first) { items.removeFirst() }
        while let last = items.last, isBlank(last) { items.removeLast() }
        guard !items.isEmpty else { return [] }
        if case .text(let text, let style) = items[0] {
            items[0] = .text(String(text.drop(while: { $0 == " " })), style)
        }
        if case .text(let text, let style) = items[items.count - 1] {
            items[items.count - 1] = .text(String(text.reversed().drop(while: { $0 == " " }).reversed()), style)
        }
        return items
    }

    private static func isBlank(_ inline: RichBlock.Inline) -> Bool {
        switch inline {
        case .lineBreak: return true
        case .text(let text, _): return text.trimmingCharacters(in: .whitespaces).isEmpty
        case .link, .image: return false
        }
    }

    /// Đoạn chữ của một phần tử (tiêu đề): khối con nếu có thì nối chữ của chúng.
    static func inlines(of element: Element, baseURL: String?, depth: Int) -> [RichBlock.Inline] {
        let parts = blocks(of: element, baseURL: baseURL, depth: depth)
        var result: [RichBlock.Inline] = []
        for (index, block) in parts.enumerated() {
            if index > 0 { result.append(.lineBreak) }
            switch block {
            case .paragraph(let inlines), .heading(_, let inlines): result += inlines
            default: result.append(.text(block.plainText, []))
            }
        }
        return trimmed(result)
    }

    /// Chữ của `pre`: giữ xuống dòng (`<br>` ⇒ xuống dòng, bỏ thẻ, giải thực thể).
    static func preformattedText(_ element: Element) -> String {
        let html = ((try? element.html()) ?? "").replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
        let stripped = html.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        return (try? Entities.unescape(stripped)) ?? stripped
    }

    // MARK: - Thuộc tính / URL

    /// Thuộc tính đã trim, rỗng ⇒ `nil`.
    static func attribute(_ element: Element, _ name: String) -> String? {
        guard element.hasAttr(name), let value = try? element.attr(name) else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// URL tuyệt đối: `//…` ⇒ https; tương đối ⇒ ghép `baseURL`; `data:` / `javascript:` ⇒ `nil`.
    static func absolute(_ raw: String, baseURL: String?) -> String? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = value.lowercased()
        guard !value.isEmpty, !lower.hasPrefix("data:"), !lower.hasPrefix("javascript:"), !lower.hasPrefix("#") else { return nil }
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") { return value }
        if value.hasPrefix("//") { return "https:" + value }
        guard let baseURL, let base = URL(string: baseURL), let resolved = URL(string: value, relativeTo: base) else { return value }
        return resolved.absoluteString
    }

    static func imageURL(_ element: Element, baseURL: String?) -> String? {
        for key in ["data-src", "data-original", "data-lazy-src", "data-url", "src"] {
            if let raw = attribute(element, key), let url = absolute(raw, baseURL: baseURL) { return url }
        }
        return nil
    }

    /// Ảnh cỡ chữ: `data-inline`, lớp `smilie` / `emoji` / `emoticon`, hoặc khai cỡ ≤ 40.
    static func isInlineImage(_ element: Element) -> Bool {
        if element.hasAttr("data-inline") { return true }
        let classes = ((try? element.className()) ?? "").lowercased()
        if ["smilie", "emoji", "emoticon"].contains(where: { classes.contains($0) }) { return true }
        let width = attribute(element, "width").flatMap { Int($0) } ?? Int.max
        let height = attribute(element, "height").flatMap { Int($0) } ?? Int.max
        return width <= 40 || height <= 40
    }

    // MARK: - Khối đặc biệt

    /// Blockquote: embed của site quen (X, Instagram, TikTok, Reddit, Threads) hoặc trích dẫn (thu gọn khi dài).
    static func quoteBlock(_ element: Element, baseURL: String?, depth: Int) -> RichBlock {
        let classes = ((try? element.className()) ?? "").lowercased()
        let embedClasses = ["twitter-tweet", "instagram-media", "tiktok-embed", "reddit-embed-bq", "text-post-media"]
        if embedClasses.contains(where: { classes.contains($0) }) {
            let link = attribute(element, "data-instgrm-permalink") ?? attribute(element, "cite")
                ?? attribute(element, "data-text-post-permalink")
                ?? (try? element.select("a[href]").last()).flatMap { attribute($0, "href") }
            if let link, let embed = RichEmbedDetector.page(url: link) { return .embed(embed) }
        }
        let inner = blocks(of: element, baseURL: baseURL, depth: depth)
        let length = inner.reduce(0) { $0 + $1.plainText.count }
        return .quote(inner, foldable: element.hasAttr("data-fold") || length > foldLength)
    }

    /// `div.fb-post` / `div.fb-video` (`data-href`) ⇒ embed Facebook.
    static func facebookEmbed(_ element: Element) -> RichBlock.Embed? {
        let classes = ((try? element.className()) ?? "").lowercased()
        guard classes.contains("fb-post") || classes.contains("fb-video"), let href = attribute(element, "data-href") else {
            return nil
        }
        return RichEmbedDetector.page(url: href)
    }

    /// Hàng của bảng (ô `th` / `td`, chữ đã gộp khoảng trắng); hàng rỗng bỏ.
    static func tableRows(_ table: Element) -> [[String]] {
        let rows = (try? table.select("tr").array()) ?? []
        return rows.compactMap { row -> [String]? in
            let cells = ((try? row.select("th, td").array()) ?? []).map {
                collapsed((try? $0.text()) ?? "").trimmingCharacters(in: .whitespaces)
            }
            return cells.contains(where: { !$0.isEmpty }) ? cells : nil
        }
    }
}
