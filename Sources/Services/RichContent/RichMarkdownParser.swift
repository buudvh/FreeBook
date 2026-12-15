import Foundation

/// Markdown của bài báo / bài trả lời (`content_format: "markdown"`, hợp đồng vbook) ⇒ `[RichBlock]` — bản gọn: tiêu đề
/// `#`, trích dẫn `>`, danh sách `-` `*` `+` / `1.`, khối mã ``` ``` ```, kẻ ngang `---`, ảnh `![alt](url)` đứng riêng
/// dòng, đoạn cách nhau bằng dòng trống; trong dòng: `**đậm**`, `*nghiêng*` / `_nghiêng_`, `` `mã` ``, `[chữ](link)`.
/// Thuần.
enum RichMarkdownParser {
    static func parse(_ markdown: String, baseURL: String?) -> [RichBlock] {
        var blocks: [RichBlock] = []
        var paragraph: [String] = []
        var quote: [String] = []
        var listItems: [String] = []
        var listOrdered = false
        var code: [String]?

        func flushParagraph() {
            guard !paragraph.isEmpty else { return }
            blocks.append(.paragraph(inlines(paragraph.joined(separator: " "), baseURL: baseURL)))
            paragraph = []
        }
        func flushQuote() {
            guard !quote.isEmpty else { return }
            let inner = parse(quote.joined(separator: "\n"), baseURL: baseURL)
            let length = inner.reduce(0) { $0 + $1.plainText.count }
            blocks.append(.quote(inner, foldable: length > RichContentParser.foldLength))
            quote = []
        }
        func flushList() {
            guard !listItems.isEmpty else { return }
            blocks.append(.list(ordered: listOrdered, items: listItems.map { [.paragraph(inlines($0, baseURL: baseURL))] }))
            listItems = []
        }
        func flushAll() {
            flushParagraph()
            flushQuote()
            flushList()
        }

        for rawLine in markdown.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if var lines = code {
                if line.hasPrefix("```") {
                    blocks.append(.code(lines.joined(separator: "\n")))
                    code = nil
                } else {
                    lines.append(rawLine)
                    code = lines
                }
                continue
            }
            if line.hasPrefix("```") {
                flushAll()
                code = []
            } else if line.isEmpty {
                flushAll()
            } else if line.hasPrefix(">") {
                flushParagraph()
                flushList()
                quote.append(String(line.dropFirst()).trimmingCharacters(in: .whitespaces))
            } else if let heading = headingLevel(line) {
                flushAll()
                let text = String(line.drop(while: { $0 == "#" })).trimmingCharacters(in: .whitespaces)
                blocks.append(.heading(level: heading, inlines(text, baseURL: baseURL)))
            } else if ["---", "***", "___"].contains(line) {
                flushAll()
                blocks.append(.rule)
            } else if let item = listItem(line) {
                flushParagraph()
                flushQuote()
                if listItems.isEmpty { listOrdered = item.ordered }
                listItems.append(item.text)
            } else if let image = standaloneImage(line, baseURL: baseURL) {
                flushAll()
                blocks.append(image)
            } else {
                flushQuote()
                flushList()
                paragraph.append(line)
            }
        }
        if let lines = code { blocks.append(.code(lines.joined(separator: "\n"))) }
        flushAll()
        return blocks
    }

    private static func headingLevel(_ line: String) -> Int? {
        let hashes = line.prefix(while: { $0 == "#" }).count
        guard (1...6).contains(hashes), line.dropFirst(hashes).first == " " else { return nil }
        return hashes
    }

    private static func listItem(_ line: String) -> (ordered: Bool, text: String)? {
        if let first = line.first, "-*+".contains(first), line.dropFirst().first == " " {
            return (false, String(line.dropFirst(2)))
        }
        let digits = line.prefix(while: { $0.isNumber })
        if !digits.isEmpty, line.dropFirst(digits.count).hasPrefix(". ") {
            return (true, String(line.dropFirst(digits.count + 2)))
        }
        return nil
    }

    private static func standaloneImage(_ line: String, baseURL: String?) -> RichBlock? {
        guard let regex = try? NSRegularExpression(pattern: "^!\\[([^\\]]*)\\]\\(([^)\\s]+)[^)]*\\)$") else { return nil }
        let ns = line as NSString
        guard let match = regex.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)),
              let url = RichContentParser.absolute(ns.substring(with: match.range(at: 2)), baseURL: baseURL) else { return nil }
        return .image(url: url, caption: ns.substring(with: match.range(at: 1)), size: nil)
    }

    /// Chữ trong dòng: link `[chữ](url)`, `**đậm**`, `*nghiêng*` / `_nghiêng_`, `` `mã` ``.
    static func inlines(_ text: String, baseURL: String?) -> [RichBlock.Inline] {
        guard let regex = try? NSRegularExpression(
            pattern: "\\[([^\\]]+)\\]\\(([^)\\s]+)[^)]*\\)|\\*\\*(.+?)\\*\\*|`([^`]+)`|\\*([^*]+)\\*|_([^_]+)_"
        ) else { return [.text(text, [])] }
        let ns = text as NSString
        var result: [RichBlock.Inline] = []
        var cursor = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            if match.range.location > cursor {
                result.append(.text(ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor)), []))
            }
            if match.range(at: 1).location != NSNotFound {
                let label = ns.substring(with: match.range(at: 1))
                let url = RichContentParser.absolute(ns.substring(with: match.range(at: 2)), baseURL: baseURL)
                result.append(url.map { .link(label, url: $0) } ?? .text(label, []))
            } else if match.range(at: 3).location != NSNotFound {
                result.append(.text(ns.substring(with: match.range(at: 3)), .bold))
            } else if match.range(at: 4).location != NSNotFound {
                result.append(.text(ns.substring(with: match.range(at: 4)), .code))
            } else {
                let group = match.range(at: 5).location != NSNotFound ? 5 : 6
                result.append(.text(ns.substring(with: match.range(at: group)), .italic))
            }
            cursor = match.range.location + match.range.length
        }
        if cursor < ns.length { result.append(.text(ns.substring(from: cursor), [])) }
        return result
    }
}
