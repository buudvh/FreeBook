import Foundation

/// Tách khối bài + đổi id hàng dàn phẳng (`ForumThreadRow`) về id bài cho các hàm theo bài của phiên.
extension ForumThreadSession {
    /// Tách khối các bài của một trang (cũng dùng ở nguồn TTS `ForumNewsTTSProvider` — id bài phải trùng màn).
    nonisolated static func parse(_ posts: [ForumPost], pageIndex: Int) -> [PostItem] {
        posts.enumerated().map { offset, post in
            PostItem(post: post, blocks: blocks(post.content, markdown: post.contentIsMarkdown, base: post.url),
                     signature: blocks(post.signature, markdown: post.signatureIsMarkdown, base: post.url),
                     id: post.id.hasPrefix("#") ? "p\(pageIndex)\(post.id)" : post.id,
                     pageIndex: pageIndex, indexInPage: offset)
        }
    }

    nonisolated private static func blocks(_ text: String, markdown: Bool, base: String) -> [RichBlock] {
        guard !text.isEmpty else { return [] }
        let baseURL = base.isEmpty ? nil : base
        return markdown ? RichMarkdownParser.parse(text, baseURL: baseURL) : RichContentParser.parse(html: text, baseURL: baseURL)
    }

    /// Một hàng hiện ra ⇒ `itemAppeared` của bài chứa nó (mọi hàng của vài bài đầu / cuối dãy đều kích tải trang trước / sau
    /// — bài dài thì hàng đầu bài khuất từ lâu mà khối cuối vẫn đang hiện).
    func rowAppeared(_ rowId: String) {
        itemAppeared(ForumThreadRow.postId(ofRow: rowId))
    }

    /// Hàng đầu màn hình đổi ⇒ bài đầu màn hình (trang đang đọc + tiến độ theo bài, nghĩa lưu không đổi).
    func noteVisibleRow(_ rowId: String?) {
        noteVisibleItem(rowId.map(ForumThreadRow.postId(ofRow:)))
    }
}
