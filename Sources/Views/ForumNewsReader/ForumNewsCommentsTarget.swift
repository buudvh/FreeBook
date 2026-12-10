import Foundation

/// Nguồn bình luận của bài báo đang mở ở sheet Tất cả bình luận.
struct ForumNewsCommentsTarget: Identifiable {
    let comment: NewsArticle.Comment
    var id: String { comment.script + "|" + comment.input }
}
