import Foundation

/// Một bài trong chủ đề diễn đàn (hợp đồng vbook `posts.js`, "Forum post fields"): định danh, người viết, nội dung
/// HTML / Markdown, chữ ký, sửa, thích / không thích, phản ứng, trả lời bài nào, đính kèm, header riêng của bài.
struct ForumPost: Identifiable, Hashable, Sendable {
    struct User: Hashable, Sendable {
        var name: String
        var id: String = ""
        var avatar: String = ""
        var link: String = ""
        var title: String = ""
        var role: String = ""
        var badges: [String] = []
        var joined: String = ""
        var postsCount: Int?
        var reputation: String = ""
        var online = false
    }

    struct Reaction: Hashable, Sendable {
        /// Emoji / tên phản ứng.
        var type: String
        var count: Int
        /// Ảnh của diễn đàn tự vẽ (hiện thay `type`).
        var icon: String = ""
        /// Ai đã phản ứng (hiện 3 người đầu).
        var users: [String] = []
    }

    struct Attachment: Hashable, Sendable {
        var type: String
        var link: String
        var name: String
        var size: String
    }

    /// `id` của script; thiếu ⇒ `floor`; thiếu nốt ⇒ vị trí trong trang (`ExtensionManager+ForumNews`).
    var id: String
    var floor: String = ""
    var url: String = ""
    var isOP = false
    var time: String = ""
    var user: User
    var content: String = ""
    var contentIsMarkdown = false
    var signature: String = ""
    var signatureIsMarkdown = false
    /// "sửa <giờ> bởi <ai> · <lý do>" — rỗng khi không sửa.
    var edited: String = ""
    var likes: Int = 0
    var dislikes: Int = 0
    var reactions: [Reaction] = []
    var replyToFloor: String = ""
    var replyToUser: String = ""
    var attachments: [Attachment] = []
    /// Header riêng của bài, đã gộp đè lên header của trang.
    var headers: [String: String] = [:]
}
