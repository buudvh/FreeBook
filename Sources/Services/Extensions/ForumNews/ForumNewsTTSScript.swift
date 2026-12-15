import Foundation

/// Chữ một "chương" TTS của màn đọc diễn đàn / tin tức (1.3.1291, plan `Docs/Plans/2026-12-11-plan-forum-news-tts.md`):
/// mỗi phần tử `lines` là **một dòng** đưa vào TTS — không rỗng, không xuống dòng trong dòng ⇒ ID dòng của
/// `ChapterTextNormalizer` = vị trí trong mảng — kèm chỗ của nó trên màn để tô câu và quy đổi tiến độ.
///
/// - Diễn đàn (anh Bửu chọn "Tên người viết rồi nội dung"): mỗi bài ⇒ dòng "<tên>:" rồi chữ các khối nội dung; bài không có
///   chữ nào đọc được thì bỏ cả tên.
/// - Khối đọc: đoạn, tiêu đề, trích dẫn, danh sách (đệ quy); bỏ ảnh, lưới ảnh, bảng, mã, kẻ ngang, media, embed, thẻ link.
///   Khối nhiều dòng (`<br>`) ⇒ mỗi dòng con một dòng TTS (`segment` = thứ tự dòng con trong khối, tách theo "\n").
/// - Khoá khối **phải trùng** khoá `RichContentView` / `RichBlockView` đặt cho `RichSelectableText`: `"<id bài>#<i>"` (tin
///   tức `"news#<i>"`), khối lồng trong trích dẫn thêm `".<j>"`, trong danh sách `".<mục>.<j>"`.
struct ForumNewsTTSScript: Sendable {
    struct Line: Sendable, Equatable {
        let text: String
        /// Chỉ số lưu tiến độ: bài trong trang (diễn đàn) / khối (tin tức).
        let itemIndex: Int
        /// Khoá khối chữ trên màn; `nil` = dòng tên người viết.
        let blockKey: String?
        /// Thứ tự dòng con trong khối.
        let segment: Int
    }

    static let newsKeyPrefix = "news"

    let lines: [Line]

    var content: String { lines.map(\.text).joined(separator: "\n") }

    func itemIndex(forLine lineId: Int) -> Int? {
        lines.indices.contains(lineId) ? lines[lineId].itemIndex : nil
    }

    /// Dòng đầu của bài / khối `itemIndex` (hoặc của bài / khối sau đó nếu nó không có chữ).
    func firstLine(atOrAfterItem itemIndex: Int) -> Int? {
        lines.firstIndex { $0.itemIndex >= itemIndex }
    }

    /// Dòng chứa chỗ bôi đen: đúng khối, dòng con `segment` (không có thì dòng con gần nhất sau đó, rồi dòng đầu khối).
    func line(blockKey: String, segment: Int) -> Int? {
        let candidates = lines.indices.filter { lines[$0].blockKey == blockKey }
        return candidates.first { lines[$0].segment >= segment } ?? candidates.first
    }

    // MARK: - Dựng

    static func forumPage(_ items: [ForumThreadSession.PostItem]) -> ForumNewsTTSScript {
        var lines: [Line] = []
        for item in items {
            let start = lines.count
            for (index, block) in item.blocks.enumerated() {
                append(block, key: "\(item.id)#\(index)", itemIndex: item.indexInPage, into: &lines)
            }
            let name = sanitized(item.post.user.name)
            if lines.count > start, !name.isEmpty {
                lines.insert(Line(text: "\(name):", itemIndex: item.indexInPage, blockKey: nil, segment: 0), at: start)
            }
        }
        return ForumNewsTTSScript(lines: lines)
    }

    /// Một dòng thông báo (không khoá khối — không tô câu), vd trang không có bài chủ thớt khi chỉ nghe chủ thớt: chương rỗng
    /// thì TTS bỏ qua kèm toast lỗi, dòng này cho trang đó trôi qua êm. `itemIndex` = bài cuối trang ⇒ "đọc từ bài đầu màn
    /// hình" ở trang này vẫn ra dòng này.
    static func notice(_ text: String, itemIndex: Int) -> ForumNewsTTSScript {
        ForumNewsTTSScript(lines: [Line(text: text, itemIndex: itemIndex, blockKey: nil, segment: 0)])
    }

    static func news(_ blocks: [RichBlock]) -> ForumNewsTTSScript {
        var lines: [Line] = []
        for (index, block) in blocks.enumerated() {
            append(block, key: "\(newsKeyPrefix)#\(index)", itemIndex: index, into: &lines)
        }
        return ForumNewsTTSScript(lines: lines)
    }

    private static func append(_ block: RichBlock, key: String, itemIndex: Int, into lines: inout [Line]) {
        switch block {
        case .paragraph(let inlines), .heading(_, let inlines):
            let parts = RichBlock.plainText(inlines).components(separatedBy: "\n")
            for (segment, part) in parts.enumerated() {
                let text = sanitized(part)
                guard !text.isEmpty else { continue }
                lines.append(Line(text: text, itemIndex: itemIndex, blockKey: key, segment: segment))
            }
        case .quote(let blocks, _):
            for (index, inner) in blocks.enumerated() {
                append(inner, key: "\(key).\(index)", itemIndex: itemIndex, into: &lines)
            }
        case .list(_, let items):
            for (itemOffset, entry) in items.enumerated() {
                for (index, inner) in entry.enumerated() {
                    append(inner, key: "\(key).\(itemOffset).\(index)", itemIndex: itemIndex, into: &lines)
                }
            }
        case .image, .gallery, .table, .code, .rule, .media, .embed, .linkCard:
            break
        }
    }

    /// Một dòng TTS: bỏ ký tự ngắt dòng lạ, khoảng trắng hai đầu.
    static func sanitized(_ text: String) -> String {
        text.replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\u{2028}", with: " ")
            .replacingOccurrences(of: "\u{2029}", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
