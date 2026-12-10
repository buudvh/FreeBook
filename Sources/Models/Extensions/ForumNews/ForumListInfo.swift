import Foundation

/// Trường riêng của item danh sách diễn đàn / tin tức (hợp đồng vbook "News & Forum Extensions › List item fields"):
/// bài báo `author` + `time`; chủ đề `avatar` (đã có ở `ExtensionItemResult`), `time`, `replies`, `views`, `board`,
/// `last_post`, `pinned` / `locked` / `hot`; ván (board) `threads` + `posts`. Mọi trường tuỳ chọn, giữ **chữ** script trả
/// (số đếm dạng "1.2K"); `time` có thể là epoch giây / ms ⇒ định dạng lúc vẽ (`ForumNewsTimeFormatter`).
public struct ForumListInfo: Hashable, Sendable {
    var time: String = ""
    var replies: String = ""
    var views: String = ""
    var board: String = ""
    var lastPostUser: String = ""
    var lastPostTime: String = ""
    var isPinned = false
    var isLocked = false
    var isHot = false
    var threadCount: String = ""
    var postCount: String = ""

    /// Không có trường nào ⇒ item không mang thông tin diễn đàn / tin tức.
    var isEmpty: Bool {
        time.isEmpty && replies.isEmpty && views.isEmpty && board.isEmpty && lastPostUser.isEmpty
            && lastPostTime.isEmpty && !isPinned && !isLocked && !isHot && threadCount.isEmpty && postCount.isEmpty
    }

    /// Item là **ván** (board): có số chủ đề / số bài mà không có giờ / số trả lời.
    var isBoard: Bool {
        (!threadCount.isEmpty || !postCount.isEmpty) && time.isEmpty && replies.isEmpty
    }
}
