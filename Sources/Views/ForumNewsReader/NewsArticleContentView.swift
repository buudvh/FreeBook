import SwiftUI

/// Nội dung màn bài báo (mockup F5): tên bài, "tác giả · thời gian · sửa …", chip tags, ảnh bìa, các khối nội dung, cuối
/// "💬 Bình luận" (khi `article.js` trả `comments`) · "Hết bài". Khối xếp thẳng trong `LazyVStack` (không qua
/// `RichContentView`) để `scrollPosition` biết khối đầu màn hình ⇒ tiến độ; chạm đúp khối chữ ⇒ đổi gốc / bản dịch như
/// `RichContentView` (nhấn giữ = bôi đen, 1.3.1286). Chạm vùng chữ ⇒ ẩn / hiện thanh trên.
struct NewsArticleContentView: View {
    let session: NewsArticleSession
    let style: RichContentStyle
    let translator: ForumNewsTextTranslator
    let topInset: CGFloat
    @Binding var presentingErrorLink: SourceErrorLink?
    let onToggleChrome: () -> Void
    let onOpenURL: (String) -> Void
    let onOpenImage: (String, [String: String]) -> Void
    let onPlayMedia: (String, [String: String]) -> Void
    let onOpenComments: (NewsArticle.Comment) -> Void

    @State private var visibleId: Int?
    @State private var originalBlocks: Set<Int> = []

    var body: some View {
        switch session.phase {
        case .loading:
            ForumNewsStatusView(state: .loading, style: style, presentingLink: $presentingErrorLink, onRetry: session.start)
                .contentShape(Rectangle())
                .onTapGesture(perform: onToggleChrome)
        case .failed(let message, let link):
            ForumNewsStatusView(state: .failed(message: message, link: link), style: style,
                                presentingLink: $presentingErrorLink, onRetry: session.start)
        case .loaded:
            if let article = session.article { content(article) }
        }
    }

    private func content(_ article: NewsArticle) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: style.fontSize * 0.7) {
                    Color.clear.frame(height: max(topInset - style.fontSize * 0.7, 0))
                    heading(article).id(-1)
                    ForEach(Array(session.blocks.enumerated()), id: \.offset) { index, block in
                        RichBlockView(
                            block: block,
                            style: style,
                            headers: article.headers,
                            translate: translator.contentText,
                            showsOriginal: originalBlocks.contains(index),
                            blockKey: "\(ForumNewsTTSScript.newsKeyPrefix)#\(index)",
                            onOpenURL: onOpenURL,
                            onOpenImage: { onOpenImage($0, article.headers) },
                            onPlayMedia: { onPlayMedia($0, article.headers) }
                        )
                        .modifier(RichContentView.OriginalToggle(isEnabled: !block.plainText.isEmpty) {
                            toggleOriginal(index, block: block)
                        })
                        .environment(\.richQuoteReveal, RichQuoteRevealAction { revealBlockTop(index, proxy: proxy) })
                        .id(index)
                    }
                    footer(article)
                }
                .scrollTargetLayout()
                .padding(.horizontal, HeaderMetrics.horizontalMargin)
                .contentShape(Rectangle())
                .onTapGesture(perform: onToggleChrome)
            }
            .scrollPosition(id: $visibleId, anchor: .top)
            .trackingRichInlineVideoScroll()
            .onChange(of: visibleId) { old, id in
                session.noteVisibleBlock(id.map { max($0, 0) })
                RichInlinePlaybackCenter.shared.noteHostTopItemChanged(from: old.map(String.init), to: id.map(String.init))
            }
            .task(id: session.scrollTarget) {
                guard let target = session.scrollTarget else { return }
                try? await Task.sleep(nanoseconds: 150_000_000)
                AppLogger.shared.log("📜 [ForumScroll] Cuộn tới khối \(target) (mở lại / nhảy trang / theo câu TTS)")
                proxy.scrollTo(target, anchor: .top)
                session.consumeScrollTarget()
            }
        }
    }

    /// Thu gọn trích dẫn dài (`RichQuoteBlockView`) khi khối của nó là khối đầu màn hình (đầu khối đã trôi lên trên) ⇒ cuộn
    /// đầu khối về đầu màn trước khi gập. Màn bài báo chừa chỗ header bằng hàng trống đầu danh sách (không `contentMargins`)
    /// nên đầu khối nằm sát mép trên — như mọi lần cuộn tới khối của màn này.
    private func revealBlockTop(_ index: Int, proxy: ScrollViewProxy) {
        guard visibleId == index else { return }
        AppLogger.shared.log("📜 [ForumScroll] Thu gọn trích dẫn ⇒ cuộn về đầu khối \(index)")
        proxy.scrollTo(index, anchor: .top)
    }

    // MARK: - Đầu / cuối bài

    private func heading(_ article: NewsArticle) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(translator.metaText(article.name.isEmpty ? (session.request.title ?? "") : article.name))
                .font(style.font(scale: 1.3, weight: .bold))
                .foregroundColor(style.textColor)
                .fixedSize(horizontal: false, vertical: true)
            if !bylineText(article).isEmpty {
                Text(bylineText(article))
                    .font(.footnote)
                    .foregroundColor(style.secondaryColor)
            }
            if !article.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(article.tags.enumerated()), id: \.offset) { _, tag in
                            Text(translator.metaText(tag))
                                .font(.caption)
                                .foregroundColor(.accentColor)
                                .padding(.horizontal, 10)
                                .frame(height: 26)
                                .background(Color.accentColor.opacity(0.18), in: Capsule())
                        }
                    }
                }
            }
            if !article.cover.isEmpty {
                Button { onOpenImage(article.cover, article.headers) } label: {
                    RichRemoteImage(url: article.cover, headers: article.headers)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// "tác giả · thời gian · sửa <edited_time>".
    private func bylineText(_ article: NewsArticle) -> String {
        let author = article.author.isEmpty ? (session.request.author ?? "") : article.author
        var parts: [String] = []
        if !author.isEmpty { parts.append(translator.metaText(author)) }
        if !article.time.isEmpty { parts.append(article.time) }
        if !article.editedTime.isEmpty { parts.append("sửa \(article.editedTime)") }
        return parts.joined(separator: " · ")
    }

    private func footer(_ article: NewsArticle) -> some View {
        VStack(spacing: 14) {
            ForEach(Array(article.comments.enumerated()), id: \.offset) { _, comment in
                Button { onOpenComments(comment) } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "bubble.left.and.bubble.right")
                        Text(translator.metaText(comment.title))
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(style.linkColor)
                    .padding(12)
                    .background(style.cardColor, in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }
            Text("Hết bài")
                .font(.footnote)
                .foregroundColor(style.secondaryColor)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 40)
        }
        .padding(.top, 12)
    }

    private func toggleOriginal(_ index: Int, block: RichBlock) {
        guard !block.plainText.isEmpty else { return }
        if originalBlocks.contains(index) {
            originalBlocks.remove(index)
        } else {
            originalBlocks.insert(index)
        }
    }
}
