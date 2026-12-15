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

    /// Ảnh cỡ chữ: có dấu (`isMarkedInline`), hoặc nằm giữa dòng chữ (`isInTextLine`) mà không khai cỡ > 120.
    static func isInlineImage(_ element: Element) -> Bool {
        if isMarkedInline(element) { return true }
        let declared = ["width", "height"].compactMap { attribute(element, $0).flatMap { Int($0) } }
        return (declared.max() ?? 0) <= 120 && isInTextLine(element)
    }

    /// Dấu ảnh cỡ chữ: `data-inline`, lớp `smilie` / `emoji` / `emoticon`, khai cỡ ≤ 40, hoặc `alt` ngắn dạng `[…]` (biểu cảm
    /// Weibo `[笑cry]` — tiện ích bỏ hết lớp / cỡ, chỉ giữ `src` + `alt`).
    static func isMarkedInline(_ element: Element) -> Bool {
        if element.hasAttr("data-inline") { return true }
        let classes = ((try? element.className()) ?? "").lowercased()
        if ["smilie", "emoji", "emoticon"].contains(where: { classes.contains($0) }) { return true }
        let width = attribute(element, "width").flatMap { Int($0) } ?? Int.max
        let height = attribute(element, "height").flatMap { Int($0) } ?? Int.max
        if width <= 40 || height <= 40 { return true }
        guard let alt = attribute(element, "alt") else { return false }
        return alt.count <= 12 && alt.hasPrefix("[") && alt.hasSuffix("]")
    }

    /// Ảnh nằm **giữa dòng chữ** của một đoạn `p` / `li` (1.3.1275, ảnh chụp của anh Bửu: Weibo chèn icon 📹 trước tên video
    /// `<p><img src="…video_default.png">Tên video</p>` ⇒ trước vẽ thành ảnh to cả bề ngang): cùng dòng — tới `<br>` / thẻ khối
    /// gần nhất, bỏ qua ảnh khác — có chữ; ảnh bọc trong `a` / `span`… thì xét tiếp anh em của thẻ bọc. Chỉ xét trong `p` /
    /// `li`: XenForo đặt ảnh thật cạnh chữ ngay trong `div` không `<br>` — ảnh đó không được thu nhỏ.
    static func isInTextLine(_ element: Element) -> Bool {
        var paragraph = element.parent()
        while let current = paragraph, inlineWrapperTags.contains(current.tagName().lowercased()) {
            paragraph = current.parent()
        }
        guard let tag = paragraph?.tagName().lowercased(), tag == "p" || tag == "li" else { return false }
        var node: Node = element
        for _ in 0..<4 {
            if lineHasText(beside: node) { return true }
            guard let parent = node.parent() as? Element, inlineWrapperTags.contains(parent.tagName().lowercased()) else {
                return false
            }
            node = parent
        }
        return false
    }

    /// Thẻ chữ có thể bọc ngoài ảnh.
    private static let inlineWrapperTags: Set<String> = ["a", "span", "b", "strong", "i", "em", "u", "s", "del", "font",
                                                         "small", "big", "sup", "sub", "label", "mark", "abbr", "cite"]
    /// Thẻ kết thúc một dòng khi dò chữ cạnh ảnh.
    private static let lineBreakingTags: Set<String> = [
        "br", "p", "li", "div", "section", "article", "header", "footer", "main", "aside", "center", "details", "summary",
        "nav", "dl", "dd", "dt", "h1", "h2", "h3", "h4", "h5", "h6", "blockquote", "ul", "ol", "table", "tr", "td", "th",
        "pre", "hr", "figure", "video", "audio", "iframe",
    ]

    /// Anh em trước hoặc sau của `node` trên cùng dòng có chữ.
    private static func lineHasText(beside node: Node) -> Bool {
        for forward in [false, true] {
            var cursor = forward ? node.nextSibling() : node.previousSibling()
            while let current = cursor {
                if let hasText = lineVerdict(current) {
                    if hasText { return true }
                    break
                }
                cursor = forward ? current.nextSibling() : current.previousSibling()
            }
        }
        return false
    }

    /// `true` = chữ, `false` = hết dòng (`<br>` / thẻ khối), `nil` = bỏ qua (khoảng trắng, ảnh, thẻ không chữ).
    private static func lineVerdict(_ node: Node) -> Bool? {
        if let text = node as? TextNode {
            return text.getWholeText().trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : true
        }
        guard let element = node as? Element else { return nil }
        let tag = element.tagName().lowercased()
        if lineBreakingTags.contains(tag) { return false }
        if tag == "img" { return nil }
        return ((try? element.text()) ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : true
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

    /// Bảng ⇒ khối (1.3.1275): trước chỉ lấy chữ nên **mọi ảnh trong bảng mất** (Weibo xếp ảnh của bài nhiều ảnh vào
    /// `<table>`; báo hay để ảnh + chú thích trong bảng). Một ảnh ⇒ ảnh có chú thích = chữ của bảng (chữ dài ⇒ ảnh rồi bảng);
    /// nhiều ảnh ⇒ lưới ảnh rồi bảng chữ nếu có. Ảnh cỡ chữ có dấu (`isMarkedInline`) không tính. Bảng không ảnh ⇒ như cũ.
    static func tableBlocks(_ table: Element, baseURL: String?) -> [RichBlock] {
        var urls: [String] = []
        var firstSize: RichBlock.MediaSize?
        for image in (try? table.select("img").array()) ?? [] where !isMarkedInline(image) {
            guard let url = imageURL(image, baseURL: baseURL), !urls.contains(url) else { continue }
            if urls.isEmpty { firstSize = declaredSize(image) }
            urls.append(url)
        }
        let rows = tableRows(table)
        let textBlocks: [RichBlock] = rows.isEmpty ? [] : [.table(rows)]
        guard let first = urls.first else { return textBlocks }
        guard urls.count == 1 else { return [.gallery(urls)] + textBlocks }
        let caption = rows.map { $0.filter { !$0.isEmpty }.joined(separator: " ") }.joined(separator: "\n")
        return caption.count <= 200
            ? [.image(url: first, caption: caption, size: firstSize)]
            : [.image(url: first, caption: "", size: firstSize)] + textBlocks
    }

    // MARK: - Cỡ khai

    /// Cỡ khai của ảnh / video (px của trang = pt): `width` + `height`, rồi `data-width` + `data-height`, rồi `style`
    /// "width: …px; height: …px". Giá trị không phải số px (`100%`, `auto`) hoặc quá nhỏ (ảnh 1 × 1 giữ chỗ) ⇒ bỏ; thiếu
    /// một chiều ⇒ `nil` (khung chờ cỡ thật đọc từ đầu tệp ảnh — `RichImageLoader`).
    static func declaredSize(_ element: Element) -> RichBlock.MediaSize? {
        for (widthKey, heightKey) in [("width", "height"), ("data-width", "data-height")] {
            if let width = pixelValue(attribute(element, widthKey)), let height = pixelValue(attribute(element, heightKey)) {
                return RichBlock.MediaSize(width: width, height: height)
            }
        }
        guard let style = attribute(element, "style")?.lowercased(),
              let width = cssPixels(style, property: "width"), let height = cssPixels(style, property: "height") else {
            return nil
        }
        return RichBlock.MediaSize(width: width, height: height)
    }

    private static let minimumDeclaredSide: Double = 4

    /// "640" / "640px" ⇒ 640; chữ khác ⇒ `nil`.
    private static func pixelValue(_ raw: String?) -> Double? {
        guard var value = raw?.lowercased().trimmingCharacters(in: .whitespaces) else { return nil }
        if value.hasSuffix("px") { value.removeLast(2) }
        guard let number = Double(value), number.isFinite, number >= minimumDeclaredSide else { return nil }
        return number
    }

    /// Số px của `property` trong `style` (đứng riêng — không ăn `max-width` / `line-height`).
    private static func cssPixels(_ style: String, property: String) -> Double? {
        let pattern = "(?:^|[;\\s])" + property + "\\s*:\\s*([0-9]+(?:\\.[0-9]+)?)px"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: style, range: NSRange(style.startIndex..., in: style)),
              let range = Range(match.range(at: 1), in: style),
              let number = Double(style[range]), number >= minimumDeclaredSide else { return nil }
        return number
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
