import Foundation
import SwiftSoup

/// HTML của bài báo / bài trả lời ⇒ `[RichBlock]` (plan `2026-12-10-plan-forum-news-extension.md` đợt C). Thuần, chạy
/// ngoài main. Markdown (`content_format: "markdown"`) ⇒ `RichMarkdownParser`.
///
/// - Thẻ khối (`p`, `div`, `section`, `h1`…`h6`, `blockquote`, `ul` / `ol`, `table`, `pre`, `hr`, `figure`, `img` lớn,
///   `video` / `audio`, `iframe`) cắt đoạn; thẻ chữ (`b` / `strong`, `i` / `em`, `code`, `s` / `del`, `a`, `span`…) gom vào
///   đoạn đang dựng, `br` = xuống dòng.
/// - Ảnh: `data-src` / `data-original` / `src` (bỏ `data:`), URL tương đối ghép `baseURL`; `img[data-inline]`, `.smilie`,
///   `.emoji` hay ảnh khai cỡ ≤ 40 ⇒ ảnh cỡ chữ trong đoạn (HardForum); ảnh nằm giữa dòng chữ của `p` / `li` và biểu cảm
///   `alt="[…]"` cũng vậy (icon 📹 / biểu cảm Weibo, 1.3.1275). Bảng có ảnh ⇒ lưới ảnh / ảnh có chú thích (`tableBlocks`).
/// - Trích dẫn: `data-fold` (HardForum) hoặc chữ > `foldLength` ⇒ thu gọn mặc định. Blockquote của X / Instagram / TikTok /
///   Reddit / Threads và `div.fb-*` ⇒ thẻ embed; iframe của site quen ⇒ embed, iframe khác bỏ (`RichEmbedDetector`).
/// - Bỏ `script`, `style`, `noscript`, `form`, `button`, `input`, `svg`, `canvas`.
enum RichContentParser {
    /// Trích dẫn dài hơn chừng này ký tự thì thu gọn (HardForum dùng 300).
    static let foldLength = 300
    /// Trần độ sâu đệ quy (HTML lỗi lồng vô hạn không làm treo).
    private static let maxDepth = 40

    private static let skippedTags: Set<String> = ["script", "style", "noscript", "form", "button", "input", "svg",
                                                   "canvas", "select", "textarea", "template", "head", "meta", "link"]
    private static let containerTags: Set<String> = ["div", "section", "article", "header", "footer", "main", "aside",
                                                     "center", "details", "summary", "nav", "dl", "dd", "dt", "body"]
    private static let paragraphTags: Set<String> = ["p", "li"]

    static func parse(html: String, baseURL: String?) -> [RichBlock] {
        let trimmed = html.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        guard let document = try? SwiftSoup.parseBodyFragment(trimmed, baseURL ?? ""), let body = document.body() else {
            return [.paragraph([.text(trimmed, [])])]
        }
        return blocks(of: body, baseURL: baseURL, depth: 0)
    }

    // MARK: - Dựng khối

    /// Các khối của mọi con của `element`.
    static func blocks(of element: Element, baseURL: String?, depth: Int) -> [RichBlock] {
        var builder = Builder(baseURL: baseURL, depth: depth)
        for node in element.getChildNodes() {
            builder.visit(node, style: [])
        }
        builder.flush()
        return builder.blocks
    }

    /// Bộ gom: khối đã xong + đoạn chữ đang dựng.
    private struct Builder {
        let baseURL: String?
        let depth: Int
        var blocks: [RichBlock] = []
        var line: [RichBlock.Inline] = []

        init(baseURL: String?, depth: Int) {
            self.baseURL = baseURL
            self.depth = depth
        }

        /// Đóng đoạn đang dựng (bỏ khoảng trắng hai đầu; đoạn rỗng bỏ).
        mutating func flush() {
            let cleaned = RichContentParser.trimmed(line)
            if !cleaned.isEmpty { blocks.append(.paragraph(cleaned)) }
            line = []
        }

        mutating func append(_ block: RichBlock) {
            flush()
            blocks.append(block)
        }

        mutating func visit(_ node: Node, style: RichBlock.Style) {
            if let text = node as? TextNode {
                let value = RichContentParser.collapsed(text.getWholeText())
                if !value.isEmpty { line.append(.text(value, style)) }
                return
            }
            guard let element = node as? Element, depth < RichContentParser.maxDepth else { return }
            let tag = element.tagName().lowercased()
            if RichContentParser.skippedTags.contains(tag) { return }
            switch tag {
            case "br":
                line.append(.lineBreak)
            case "h1", "h2", "h3", "h4", "h5", "h6":
                let level = Int(tag.dropFirst()) ?? 2
                let inlines = RichContentParser.inlines(of: element, baseURL: baseURL, depth: depth + 1)
                if !inlines.isEmpty { append(.heading(level: level, inlines)) }
            case "blockquote":
                append(RichContentParser.quoteBlock(element, baseURL: baseURL, depth: depth + 1))
            case "ul", "ol":
                let items = element.children().array().filter { $0.tagName().lowercased() == "li" }
                    .map { RichContentParser.blocks(of: $0, baseURL: baseURL, depth: depth + 1) }
                    .filter { !$0.isEmpty }
                if !items.isEmpty { append(.list(ordered: tag == "ol", items: items)) }
            case "table":
                for block in RichContentParser.tableBlocks(element, baseURL: baseURL) { append(block) }
            case "pre":
                let code = RichContentParser.preformattedText(element)
                if !code.isEmpty { append(.code(code)) }
            case "hr":
                append(.rule)
            case "img":
                visitImage(element)
            case "figure":
                visitFigure(element, style: style)
            case "video", "audio":
                visitMedia(element, kind: tag == "video" ? .video : .audio)
            case "iframe":
                let src = ["src", "data-src", "data-s9e-mediaembed-src"]
                    .lazy.compactMap { RichContentParser.attribute(element, $0) }.first ?? ""
                if let embed = RichEmbedDetector.iframe(src: src) { append(.embed(embed)) }
            case "a":
                visitLink(element, style: style)
            case "b", "strong":
                visitChildren(element, style: style.union(.bold))
            case "i", "em", "cite":
                visitChildren(element, style: style.union(.italic))
            case "code", "kbd", "samp", "tt":
                visitChildren(element, style: style.union(.code))
            case "s", "del", "strike":
                visitChildren(element, style: style.union(.strike))
            default:
                if let embed = RichContentParser.facebookEmbed(element) {
                    append(.embed(embed))
                } else if RichContentParser.containerTags.contains(tag) || RichContentParser.paragraphTags.contains(tag) {
                    flush()
                    visitChildren(element, style: style)
                    flush()
                } else {
                    visitChildren(element, style: style)
                }
            }
        }

        mutating func visitChildren(_ element: Element, style: RichBlock.Style) {
            var child = Builder(baseURL: baseURL, depth: depth + 1)
            child.line = line
            for node in element.getChildNodes() { child.visit(node, style: style) }
            line = child.line
            for block in child.blocks {
                // Khối con cắt đoạn: đoạn đang dựng (đã được con dùng làm đầu) nằm trong khối đầu của con.
                blocks.append(block)
            }
        }

        mutating func visitImage(_ element: Element) {
            guard let url = RichContentParser.imageURL(element, baseURL: baseURL) else { return }
            if RichContentParser.isInlineImage(element) {
                line.append(.image(url: url))
            } else {
                let caption = RichContentParser.attribute(element, "title") ?? ""
                append(.image(url: url, caption: caption, size: RichContentParser.declaredSize(element)))
            }
        }

        mutating func visitFigure(_ element: Element, style: RichBlock.Style) {
            let caption = RichContentParser.collapsed((try? element.select("figcaption").first()?.text()) ?? "")
                .trimmingCharacters(in: .whitespaces)
            if let image = try? element.select("img").first(), let url = RichContentParser.imageURL(image, baseURL: baseURL) {
                append(.image(url: url, caption: caption, size: RichContentParser.declaredSize(image)))
                return
            }
            flush()
            visitChildren(element, style: style)
            flush()
        }

        mutating func visitMedia(_ element: Element, kind: RichBlock.MediaKind) {
            let src = RichContentParser.attribute(element, "src")
                ?? (try? element.select("source[src]").first()).flatMap { RichContentParser.attribute($0, "src") }
            guard let src, let resolved = RichContentParser.absolute(src, baseURL: baseURL) else { return }
            let poster = RichContentParser.attribute(element, "poster").flatMap { RichContentParser.absolute($0, baseURL: baseURL) } ?? ""
            append(.media(kind, src: resolved, poster: poster, size: RichContentParser.declaredSize(element)))
        }

        mutating func visitLink(_ element: Element, style: RichBlock.Style) {
            let href = RichContentParser.attribute(element, "href").flatMap { RichContentParser.absolute($0, baseURL: baseURL) }
            let hasImage = ((try? element.select("img").size()) ?? 0) > 0
            let text = RichContentParser.collapsed((try? element.text()) ?? "").trimmingCharacters(in: .whitespaces)
            guard let href, !hasImage, !text.isEmpty else {
                visitChildren(element, style: style)
                return
            }
            line.append(.link(text, url: href))
        }
    }
}
