import Foundation

/// Một khối nội dung của bài báo / bài trả lời diễn đàn (plan `2026-12-10-plan-forum-news-extension.md` đợt C, anh Bửu chọn
/// "bộ vẽ gốc SwiftUI"): HTML / Markdown của tiện ích được `RichContentParser` tách thành khối rồi `RichContentView` vẽ.
/// Thuần dữ liệu, `Sendable` — tách ngoài main.
indirect enum RichBlock: Hashable, Sendable {
    /// Đoạn chữ trong một khối.
    enum Inline: Hashable, Sendable {
        case text(String, Style)
        case link(String, url: String)
        /// Ảnh cỡ chữ (smilie, `img[data-inline]`, icon / biểu cảm giữa dòng chữ — `RichContentParser.isInlineImage`).
        case image(url: String)
        case lineBreak
    }

    struct Style: OptionSet, Hashable, Sendable {
        let rawValue: Int
        static let bold = Style(rawValue: 1)
        static let italic = Style(rawValue: 2)
        static let code = Style(rawValue: 4)
        static let strike = Style(rawValue: 8)
    }

    enum MediaKind: String, Hashable, Sendable {
        case video
        case audio
    }

    /// Cỡ khai trong HTML của ảnh / video (`width` / `height`, `data-width` / `data-height`, `style` px) — px của trang = pt
    /// như trình duyệt. Có cỡ ⇒ khung ảnh / video đúng cỡ ngay từ lúc dựng, không chờ ảnh về.
    struct MediaSize: Hashable, Sendable {
        let width: Double
        let height: Double
    }

    /// Nội dung nhúng của site quen (YouTube, Vimeo, X…): thẻ xem trước, chạm phát tại chỗ (`playerURL`) / mở trang.
    struct Embed: Hashable, Sendable {
        let site: String
        /// Trang gốc (mở trình duyệt).
        let pageURL: String
        /// Khung phát nhúng (WKWebView); rỗng ⇒ chỉ mở trang.
        let playerURL: String
        let thumbnail: String?
    }

    case paragraph([Inline])
    case heading(level: Int, [Inline])
    case image(url: String, caption: String, size: MediaSize?)
    /// Lưới ảnh vuông (bảng chỉ chứa ảnh — Weibo xếp ảnh của bài nhiều ảnh vào `<table>`); chạm một ô mở trình xem ảnh.
    case gallery([String])
    /// Trích dẫn (lồng nhau được); `foldable` ⇒ dài, thu gọn mặc định (`data-fold` hoặc > `RichContentParser.foldLength`).
    case quote([RichBlock], foldable: Bool)
    case list(ordered: Bool, items: [[RichBlock]])
    case table([[String]])
    case code(String)
    case rule
    case media(MediaKind, src: String, poster: String, size: MediaSize?)
    case embed(Embed)
    /// Thẻ link đứng riêng (iframe lạ đã đổi thành link, "Mở nội dung nhúng"…).
    case linkCard(url: String, title: String)

    /// Chữ trơn của khối (dịch cả khối một lượt, nhấn giữ xem gốc, đếm độ dài).
    var plainText: String {
        switch self {
        case .paragraph(let inlines), .heading(_, let inlines):
            return Self.plainText(inlines)
        case .image(_, let caption, _):
            return caption
        case .quote(let blocks, _):
            return blocks.map(\.plainText).filter { !$0.isEmpty }.joined(separator: "\n")
        case .list(_, let items):
            return items.map { $0.map(\.plainText).joined(separator: " ") }.joined(separator: "\n")
        case .table(let rows):
            return rows.map { $0.joined(separator: " · ") }.joined(separator: "\n")
        case .code(let text):
            return text
        case .linkCard(_, let title):
            return title
        case .rule, .media, .embed, .gallery:
            return ""
        }
    }

    static func plainText(_ inlines: [Inline]) -> String {
        inlines.map { inline -> String in
            switch inline {
            case .text(let text, _): return text
            case .link(let text, _): return text
            case .image: return ""
            case .lineBreak: return "\n"
            }
        }.joined()
    }
}
