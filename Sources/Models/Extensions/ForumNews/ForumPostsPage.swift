import Foundation

/// Một trang của chủ đề (hợp đồng vbook `posts.js`): `data` là mảng bài **hoặc** `{ posts, page, total_pages, headers }`;
/// `data2` là token trang sau (rỗng / trùng token vào ⇒ hết). Có `total_pages` ⇒ app nhảy được trang bằng số trang.
struct ForumPostsPage: Hashable, Sendable {
    var posts: [ForumPost]
    /// Số trang script khai (`page`); `nil` = dạng mảng trần.
    var page: Int?
    var totalPages: Int?
    /// Token trang kế; `nil` = hết.
    var next: String?
    /// Header cho ảnh / video / âm thanh của cả trang.
    var headers: [String: String]
}
