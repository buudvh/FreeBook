import SwiftUI

/// Hàng phản ứng của một bài (mockup F3: "👍 12 · ❤️ 3 · 3 người đầu" + thích / không thích): mỗi phản ứng một viên
/// (ảnh của diễn đàn nếu có, không thì `type` — emoji / tên), cuộn ngang khi dài; dòng dưới là 3 người đầu của phản ứng
/// đông nhất. Chỉ đọc — app không thích / phản ứng hộ (hợp đồng vbook).
struct ForumPostReactionsRow: View {
    let post: ForumPost
    let style: RichContentStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(post.reactions.enumerated()), id: \.offset) { _, reaction in
                        pill {
                            if !reaction.icon.isEmpty {
                                RemoteCoverImage(url: reaction.icon, referer: post.headers["Referer"], contentMode: .fit,
                                                 placeholderSymbol: "face.smiling")
                                    .frame(width: 16, height: 16)
                            } else {
                                Text(reaction.type)
                            }
                            if reaction.count > 0 { Text("\(reaction.count)") }
                        }
                    }
                    if post.likes > 0 {
                        pill {
                            Image(systemName: "hand.thumbsup")
                            Text("\(post.likes)")
                        }
                    }
                    if post.dislikes > 0 {
                        pill {
                            Image(systemName: "hand.thumbsdown")
                            Text("\(post.dislikes)")
                        }
                    }
                }
            }
            if let users = topUsers {
                Text(users)
                    .font(.caption2)
                    .foregroundColor(style.secondaryColor)
                    .lineLimit(1)
            }
        }
    }

    private func pill<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 4, content: content)
            .font(.caption)
            .foregroundColor(style.textColor)
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(style.cardColor, in: Capsule())
    }

    /// "A, B, C và N người khác" của phản ứng đông nhất có danh sách người.
    private var topUsers: String? {
        guard let reaction = post.reactions.filter({ !$0.users.isEmpty }).max(by: { $0.count < $1.count }) else { return nil }
        let names = reaction.users.prefix(3).joined(separator: ", ")
        let others = max(reaction.count - min(reaction.users.count, 3), 0)
        return others > 0 ? "\(names) và \(others) người khác" : names
    }
}
