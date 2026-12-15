import Foundation

/// Một hàng của chủ đề diễn đàn đã **dàn phẳng** (đợt tái cấu trúc ảnh / video — anh Bửu: "diễn đàn mở video, ảnh dễ vỡ giao
/// diện", kế hoạch 2026-12-15 mục 8): mỗi bài thành hàng **đầu bài**, mỗi khối nội dung một hàng, hàng **cuối bài** (phản
/// ứng, đính kèm, chữ ký) — như màn bài báo (`NewsArticleContentView`). `LazyVStack` dựng / gỡ theo khối và
/// `scrollPosition` giữ đúng **khối** đầu màn hình; trước đây cả bài là một hàng ⇒ ảnh / video trong bài đổi cỡ thì mọi thứ
/// phía dưới trong cùng bài trôi (lý do của vá neo video 1.3.1296).
///
/// Id hàng đầu bài = đúng `PostItem.id` (đích `scrollTo` khi mở lại / nhảy trang / theo câu TTS, mốc tiến độ); hàng khối
/// `<id bài>\u{1F}<i>`, hàng cuối `<id bài>\u{1F}f` — `postId(ofRow:)` đổi ngược. Không dùng vị trí trong mảng làm id (chèn
/// trang trước làm lệch mọi vị trí).
struct ForumThreadRow: Identifiable, Sendable {
    enum Kind: Equatable, Sendable {
        /// Đầu bài: avatar, tên, dòng meta, "↪ trả lời"; `separator` = vạch ngăn phía trên bài.
        case header(separator: Separator)
        /// Khối thứ `index` của `PostItem.blocks`.
        case block(index: Int)
        /// Phản ứng + đính kèm + chữ ký.
        case footer
    }

    /// Vạch ngăn trên đầu bài: không (bài đầu dãy), vạch mảnh (cùng trang), "Trang N" (sang trang mới).
    enum Separator: Equatable, Sendable {
        case none
        case thin
        case page(Int)
    }

    let id: String
    let item: ForumThreadSession.PostItem
    let kind: Kind
    /// Hàng cuối cùng của bài ⇒ chừa lề dưới bài.
    let closesPost: Bool

    var postId: String { item.id }

    private static let idSeparator: Character = "\u{1F}"

    /// Id bài của hàng `rowId` (hàng đầu bài: chính nó).
    static func postId(ofRow rowId: String) -> String {
        guard let cut = rowId.lastIndex(of: idSeparator) else { return rowId }
        return String(rowId[..<cut])
    }

    /// Dàn các bài thành hàng (theo thứ tự). Vạch ngăn xét bài **liền trước trong danh sách này** — danh sách đã lọc (chỉ chủ
    /// thớt) thì vạch "Trang N" vẫn đúng chỗ sang trang.
    static func rows(for items: [ForumThreadSession.PostItem]) -> [ForumThreadRow] {
        var rows: [ForumThreadRow] = []
        rows.reserveCapacity(items.count * 4)
        for (position, item) in items.enumerated() {
            let separator: Separator
            if position == 0 {
                separator = .none
            } else if items[position - 1].pageIndex != item.pageIndex {
                separator = .page(item.pageIndex)
            } else {
                separator = .thin
            }
            let hasFooter = hasFooter(item)
            let lastBlock = item.blocks.count - 1
            rows.append(ForumThreadRow(id: item.id, item: item, kind: .header(separator: separator),
                                       closesPost: lastBlock < 0 && !hasFooter))
            for index in item.blocks.indices {
                rows.append(ForumThreadRow(id: "\(item.id)\(Self.idSeparator)\(index)", item: item, kind: .block(index: index),
                                           closesPost: index == lastBlock && !hasFooter))
            }
            if hasFooter {
                rows.append(ForumThreadRow(id: "\(item.id)\(Self.idSeparator)f", item: item, kind: .footer, closesPost: true))
            }
        }
        return rows
    }

    private static func hasFooter(_ item: ForumThreadSession.PostItem) -> Bool {
        let post = item.post
        return !post.reactions.isEmpty || post.likes > 0 || post.dislikes > 0 || !post.attachments.isEmpty
            || !item.signature.isEmpty
    }
}
