import Foundation

/// Tên chủ đề có nhãn (hợp đồng vbook: `<tag bg="#ffcc00" color="#000000">review</tag> Title`, `Title <tag>solved</tag>`;
/// `bg` / `color` dạng `#RRGGBB` / `#AARRGGBB`, đều tuỳ chọn — thiếu ⇒ màu nhấn). Tách thành đoạn chữ / nhãn để danh sách
/// vẽ nhãn thành chip trong tên. Script phải escape `&` `<` `>` của chữ ⇒ giải lại ở đây. Thuần.
enum ThreadTitleTagParser {
    struct Segment: Hashable, Sendable {
        enum Kind: Hashable, Sendable {
            case text
            /// `background` / `foreground` = chuỗi hex gốc (`nil` ⇒ màu nhấn).
            case tag(background: String?, foreground: String?)
        }

        let kind: Kind
        let text: String
    }

    private static let tagPattern = try? NSRegularExpression(
        pattern: "<tag\\b([^>]*)>(.*?)</tag>", options: [.caseInsensitive, .dotMatchesLineSeparators]
    )
    private static let attributePattern = try? NSRegularExpression(
        pattern: "(bg|color)\\s*=\\s*[\"']?(#[0-9a-fA-F]{6,8})", options: [.caseInsensitive]
    )

    /// Có nhãn ⇒ các đoạn theo thứ tự; không có ⇒ một đoạn chữ.
    static func segments(_ raw: String) -> [Segment] {
        guard raw.range(of: "<tag", options: .caseInsensitive) != nil, let tagPattern else {
            return [Segment(kind: .text, text: unescape(raw))]
        }
        let ns = raw as NSString
        var result: [Segment] = []
        var cursor = 0
        for match in tagPattern.matches(in: raw, range: NSRange(location: 0, length: ns.length)) {
            if match.range.location > cursor {
                appendText(ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor)), to: &result)
            }
            let attributes = ns.substring(with: match.range(at: 1))
            let label = unescape(ns.substring(with: match.range(at: 2))).trimmingCharacters(in: .whitespacesAndNewlines)
            if !label.isEmpty {
                let colors = colorAttributes(attributes)
                result.append(Segment(kind: .tag(background: colors["bg"], foreground: colors["color"]), text: label))
            }
            cursor = match.range.location + match.range.length
        }
        if cursor < ns.length {
            appendText(ns.substring(from: cursor), to: &result)
        }
        return result.isEmpty ? [Segment(kind: .text, text: unescape(raw))] : result
    }

    /// Tên trơn (bỏ nhãn) — dùng làm tên sách / tìm kiếm.
    static func plainTitle(_ raw: String) -> String {
        segments(raw).filter { $0.kind == .text }.map(\.text).joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func appendText(_ text: String, to result: inout [Segment]) {
        let value = unescape(text)
        guard !value.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        result.append(Segment(kind: .text, text: value))
    }

    private static func colorAttributes(_ text: String) -> [String: String] {
        guard let attributePattern else { return [:] }
        let ns = text as NSString
        var result: [String: String] = [:]
        for match in attributePattern.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            result[ns.substring(with: match.range(at: 1)).lowercased()] = ns.substring(with: match.range(at: 2))
        }
        return result
    }

    private static func unescape(_ text: String) -> String {
        text.replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
    }
}
