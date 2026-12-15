import Foundation

/// Bộ ảnh mở trong trình xem ảnh vuốt ngang (`RichImageViewer`, kế hoạch 2026-12-15 mục 21 — anh Bửu): mọi ảnh **khối** của
/// chủ đề (các bài đang hiện, theo thứ tự) / bài báo (bìa + nội dung), mỗi ảnh kèm header của bài chứa nó (Referer, Cookie…).
///
/// - Lấy từ `.image`, `.gallery`, đệ quy vào trích dẫn và danh sách; bỏ ảnh cỡ chữ trong dòng (smilie) và chữ ký.
/// - Bỏ trùng theo URL (giữ lần đầu).
/// - Ảnh được chạm không nằm trong bộ (ảnh to lỡ nằm cạnh chữ — `RichInlineParagraphView`) ⇒ bộ một ảnh.
struct RichImageGallery: Identifiable, Equatable {
    struct Entry: Equatable {
        let url: String
        let headers: [String: String]
    }

    /// Mỗi lần mở là một bộ mới (mở lại đúng ảnh vừa đóng vẫn trình bày lại).
    let id = UUID()
    let entries: [Entry]
    let startIndex: Int

    /// Bộ quanh ảnh `url`: `sources` = từng nhóm khối kèm header của nó, theo thứ tự hiện.
    static func around(url: String, headers: [String: String],
                       sources: [(blocks: [RichBlock], headers: [String: String])],
                       leading: [Entry] = []) -> RichImageGallery {
        var entries = leading
        var seen = Set(leading.map(\.url))
        for source in sources {
            for image in imageURLs(in: source.blocks) where seen.insert(image).inserted {
                entries.append(Entry(url: image, headers: source.headers))
            }
        }
        guard let index = entries.firstIndex(where: { $0.url == url }) else {
            return RichImageGallery(entries: [Entry(url: url, headers: headers)], startIndex: 0)
        }
        return RichImageGallery(entries: entries, startIndex: index)
    }

    /// URL ảnh khối trong `blocks` theo thứ tự (kể cả trong trích dẫn / danh sách).
    static func imageURLs(in blocks: [RichBlock]) -> [String] {
        var urls: [String] = []
        func visit(_ blocks: [RichBlock]) {
            for block in blocks {
                switch block {
                case .image(let url, _, _):
                    urls.append(url)
                case .gallery(let list):
                    urls += list
                case .quote(let inner, _):
                    visit(inner)
                case .list(_, let items):
                    items.forEach(visit)
                default:
                    break
                }
            }
        }
        visit(blocks)
        return urls
    }

    static func == (lhs: RichImageGallery, rhs: RichImageGallery) -> Bool {
        lhs.id == rhs.id
    }
}
