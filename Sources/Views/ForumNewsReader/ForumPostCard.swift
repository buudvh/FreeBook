import SwiftUI

/// Một bài trong chủ đề (mockup F3 đã duyệt): avatar · tên · badge "Chủ thớt" (`is_op`) · "#floor · giờ · sửa …" · dòng
/// "title · role · badges · N bài" · "↪ trả lời #floor user" · nội dung (`RichContentView`) · reactions + thích / không
/// thích · đính kèm (chạm mở link) · chữ ký (mờ, vạch đứt). Chữ người viết / chức danh qua `translator.metaText`.
struct ForumPostCard: View {
    let item: ForumThreadSession.PostItem
    let style: RichContentStyle
    let translator: ForumNewsTextTranslator
    let onOpenURL: (String) -> Void
    let onOpenImage: (String, [String: String]) -> Void
    let onPlayMedia: (String, [String: String]) -> Void

    private var post: ForumPost { item.post }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if !post.replyToFloor.isEmpty || !post.replyToUser.isEmpty {
                replyLine
            }
            RichContentView(
                blocks: item.blocks,
                style: style,
                headers: post.headers,
                translate: translator.contentText,
                blockKeyPrefix: item.id,
                onOpenURL: onOpenURL,
                onOpenImage: { onOpenImage($0, post.headers) },
                onPlayMedia: { onPlayMedia($0, post.headers) }
            )
            if !post.reactions.isEmpty || post.likes > 0 || post.dislikes > 0 {
                ForumPostReactionsRow(post: post, style: style)
            }
            ForEach(Array(post.attachments.enumerated()), id: \.offset) { _, attachment in
                attachmentRow(attachment)
            }
            if !item.signature.isEmpty {
                signature
            }
        }
        .padding(.vertical, 14)
    }

    // MARK: - Đầu bài

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            avatar
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(translator.metaText(post.user.name))
                        .font(style.font(scale: 0.85, weight: .semibold))
                        .foregroundColor(style.textColor)
                        .lineLimit(1)
                    if post.isOP {
                        Text("Chủ thớt")
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(.accentColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.18), in: Capsule())
                    }
                    if post.user.online {
                        Circle().fill(Color.green).frame(width: 7, height: 7)
                            .accessibilityLabel("Đang trực tuyến")
                    }
                }
                if !metaLine.isEmpty {
                    Text(metaLine)
                        .font(.caption)
                        .foregroundColor(style.secondaryColor)
                        .lineLimit(1)
                }
                if !userLine.isEmpty {
                    Text(userLine)
                        .font(.caption)
                        .foregroundColor(style.secondaryColor)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var avatar: some View {
        ZStack {
            Circle().fill(style.cardColor)
            if post.user.avatar.isEmpty {
                Text(String(post.user.name.prefix(1)).uppercased())
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(style.secondaryColor)
            } else {
                RemoteCoverImage(url: post.user.avatar, referer: post.headers["Referer"] ?? post.headers["referer"],
                                 placeholderSymbol: "person.fill")
            }
        }
        .frame(width: 36, height: 36)
        .clipShape(Circle())
    }

    /// "#floor · giờ · sửa …".
    private var metaLine: String {
        var parts: [String] = []
        if !post.floor.isEmpty { parts.append(post.floor.hasPrefix("#") ? post.floor : "#\(post.floor)") }
        if !post.time.isEmpty { parts.append(post.time) }
        if !post.edited.isEmpty { parts.append(post.edited) }
        return parts.joined(separator: " · ")
    }

    /// "title · role · badges · N bài · uy tín · tham gia".
    private var userLine: String {
        var parts: [String] = []
        for value in [post.user.title, post.user.role] where !value.isEmpty { parts.append(translator.metaText(value)) }
        parts += post.user.badges.map(translator.metaText)
        if let count = post.user.postsCount { parts.append("\(count) bài") }
        if !post.user.reputation.isEmpty { parts.append("uy tín \(post.user.reputation)") }
        if !post.user.joined.isEmpty { parts.append("tham gia \(post.user.joined)") }
        return parts.joined(separator: " · ")
    }

    private var replyLine: some View {
        let floor = post.replyToFloor.isEmpty ? "" : (post.replyToFloor.hasPrefix("#") ? post.replyToFloor : "#\(post.replyToFloor)")
        let label = ["↪ trả lời", floor, translator.metaText(post.replyToUser)].filter { !$0.isEmpty }.joined(separator: " ")
        return Text(label)
            .font(.caption)
            .foregroundColor(style.secondaryColor)
            .lineLimit(1)
    }

    // MARK: - Cuối bài

    private func attachmentRow(_ attachment: ForumPost.Attachment) -> some View {
        Button { onOpenURL(attachment.link) } label: {
            HStack(spacing: 8) {
                Image(systemName: "paperclip")
                Text(attachment.name)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if !attachment.size.isEmpty {
                    Text("· \(attachment.size)")
                        .foregroundColor(style.secondaryColor)
                }
                Spacer(minLength: 0)
            }
            .font(.footnote)
            .foregroundColor(style.linkColor)
            .padding(10)
            .background(style.cardColor, in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    private var signature: some View {
        VStack(alignment: .leading, spacing: 6) {
            Line()
                .stroke(style.secondaryColor.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .frame(height: 1)
            RichContentView(
                blocks: item.signature,
                style: { var small = style; small.fontSize *= 0.8; return small }(),
                headers: post.headers,
                translate: translator.contentText,
                onOpenURL: onOpenURL,
                onOpenImage: { onOpenImage($0, post.headers) },
                onPlayMedia: { onPlayMedia($0, post.headers) }
            )
            .opacity(0.6)
        }
    }

    /// Vạch ngang (nét đứt của chữ ký).
    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: 0, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.width, y: rect.midY))
            return path
        }
    }
}
