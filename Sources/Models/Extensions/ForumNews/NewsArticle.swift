import Foundation

/// Bài báo (hợp đồng vbook `article.js`): đầu bài (tên, tác giả, bìa, giờ, giờ sửa, tên nguồn, tags), nội dung HTML /
/// Markdown, header cho ảnh / video / bìa, nguồn bình luận (`{ title, input, script }` như `comments` của `detail.js`).
struct NewsArticle: Hashable, Sendable {
    var name: String
    var author: String
    var cover: String
    var time: String
    var editedTime: String
    var sourceName: String
    var tags: [String]
    var content: String
    var contentIsMarkdown: Bool
    var headers: [String: String]
    var comments: [Comment]

    struct Comment: Hashable, Sendable {
        var title: String
        var input: String
        var script: String
    }
}
