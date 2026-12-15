import SwiftUI

/// Hàng **cuối bài** của chủ đề đã dàn phẳng (`ForumThreadRow.Kind.footer`; trước là phần cuối của `ForumPostCard`, mockup
/// F3): phản ứng + thích / không thích, đính kèm (chạm mở link), chữ ký (mờ, vạch đứt — `RichContentView` cỡ chữ nhỏ, không
/// khoá khối: TTS không đọc chữ ký). Chỉ có khi bài có ít nhất một trong ba phần (`ForumThreadRow.rows`).
struct ForumPostFooterRow: View {
    let item: ForumThreadSession.PostItem
    let style: RichContentStyle
    let translator: ForumNewsTextTranslator
    let onOpenURL: (String) -> Void
    let onOpenImage: (String, [String: String]) -> Void
    let onPlayMedia: (String, [String: String]) -> Void

    private var post: ForumPost { item.post }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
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
    }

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
