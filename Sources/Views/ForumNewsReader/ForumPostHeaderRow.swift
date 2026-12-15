import SwiftUI

/// Hàng **đầu bài** của chủ đề đã dàn phẳng (`ForumThreadRow.Kind.header`; trước là phần đầu của `ForumPostCard`, mockup
/// F3): vạch ngăn phía trên (mảnh / "Trang N"), avatar · tên · badge "Chủ thớt" (`is_op`) · chấm trực tuyến, dòng
/// "#floor · giờ · sửa …", dòng "title · role · badges · N bài", "↪ trả lời #floor user" (có tầng ⇒ chạm nhảy tới bài gốc —
/// `onTapReply`, kế hoạch 2026-12-15 mục 21). Chữ người viết / chức danh qua `translator.metaText`. Nội dung bài là các
/// hàng khối sau nó.
struct ForumPostHeaderRow: View {
    let item: ForumThreadSession.PostItem
    let separator: ForumThreadRow.Separator
    let totalPages: Int?
    let style: RichContentStyle
    let translator: ForumNewsTextTranslator
    /// Chạm dòng "↪ trả lời" (chỉ khi bài có tầng được trả lời).
    var onTapReply: (() -> Void)? = nil

    private var post: ForumPost { item.post }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            separatorView
            VStack(alignment: .leading, spacing: 10) {
                header
                if !post.replyToFloor.isEmpty || !post.replyToUser.isEmpty {
                    replyLine
                }
            }
            .padding(.top, 14)
        }
    }

    // MARK: - Vạch ngăn

    @ViewBuilder
    private var separatorView: some View {
        switch separator {
        case .none:
            EmptyView()
        case .thin:
            Divider().overlay(style.secondaryColor.opacity(0.25))
        case .page(let pageIndex):
            HStack(spacing: 10) {
                line
                Text(Self.pageLabel(pageIndex, totalPages: totalPages))
                    .font(.caption.weight(.semibold))
                    .foregroundColor(style.secondaryColor)
                    .fixedSize()
                line
            }
            .padding(.vertical, 12)
        }
    }

    private var line: some View {
        Rectangle()
            .fill(style.secondaryColor.opacity(0.3))
            .frame(height: 1)
    }

    /// "Trang i/N" hoặc "Trang i" (chưa biết tổng).
    static func pageLabel(_ pageIndex: Int, totalPages: Int?) -> String {
        if let totalPages { return "Trang \(pageIndex + 1)/\(totalPages)" }
        return "Trang \(pageIndex + 1)"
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

    @ViewBuilder
    private var replyLine: some View {
        let floor = post.replyToFloor.isEmpty ? "" : (post.replyToFloor.hasPrefix("#") ? post.replyToFloor : "#\(post.replyToFloor)")
        let label = ["↪ trả lời", floor, translator.metaText(post.replyToUser)].filter { !$0.isEmpty }.joined(separator: " ")
        if let onTapReply, !floor.isEmpty {
            Button(action: onTapReply) {
                Text(label)
                    .font(.caption)
                    .foregroundColor(style.linkColor)
                    .lineLimit(1)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Tới bài \(floor)")
        } else {
            Text(label)
                .font(.caption)
                .foregroundColor(style.secondaryColor)
                .lineLimit(1)
        }
    }
}
