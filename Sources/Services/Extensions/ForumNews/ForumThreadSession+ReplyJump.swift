import Foundation

/// Chạm "↪ trả lời #tầng" ở đầu bài ⇒ cuộn tới bài gốc (kế hoạch 2026-12-15 mục 21, anh Bửu).
extension ForumThreadSession {
    enum ReplyJumpResult: Equatable {
        /// Bài gốc đã tải ⇒ đã đặt `scrollTarget`.
        case scrolled
        /// Bài gốc đã tải nhưng đang bị ẩn (chỉ xem chủ thớt).
        case hidden
        /// Không có trong các trang đã tải (bài ở trang khác / tầng không khớp).
        case notLoaded
    }

    /// Tìm bài có tầng = tầng mà `item` trả lời rồi cuộn tới. Tầng so sau khi bỏ `#` và khoảng trắng ở hai phía; nhiều bài
    /// trùng tầng (nguồn đánh lại số) ⇒ bài gần nhất **phía trước** bài đang trả lời, không có thì bài đầu tiên.
    func jumpToReplyTarget(of item: PostItem) -> ReplyJumpResult {
        let floor = Self.normalizedFloor(item.post.replyToFloor)
        guard !floor.isEmpty else { return .notLoaded }
        let current = items.firstIndex { $0.id == item.id } ?? items.count
        let matches = items.indices.filter { $0 != current && Self.normalizedFloor(items[$0].post.floor) == floor }
        guard let index = matches.last(where: { $0 < current }) ?? matches.first else { return .notLoaded }
        let target = items[index]
        guard rows.contains(where: { $0.id == target.id }) else { return .hidden }
        follow(itemId: target.id)
        return .scrolled
    }

    nonisolated static func normalizedFloor(_ floor: String) -> String {
        var text = floor.trimmingCharacters(in: .whitespacesAndNewlines)
        while text.hasPrefix("#") { text.removeFirst() }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
