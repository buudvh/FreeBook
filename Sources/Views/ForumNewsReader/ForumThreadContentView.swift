import SwiftUI

/// Nội dung một trang của chủ đề (mockup F3): các `ForumPostCard` xếp dọc, vạch ngăn mảnh, cuối trang "Hết trang N".
/// Bài đầu màn hình (`scrollPosition`) ⇒ `session.noteVisibleItem` (tiến độ); đổi trang ⇒ cuộn về đầu; mở lại từ Kệ ⇒
/// cuộn tới bài đã đọc (`session.scrollTarget`). Chạm vùng chữ ⇒ `onToggleChrome` (ẩn / hiện hai thanh).
struct ForumThreadContentView: View {
    let session: ForumThreadSession
    let style: RichContentStyle
    let translator: ForumNewsTextTranslator
    let topInset: CGFloat
    let bottomInset: CGFloat
    @Binding var presentingErrorLink: SourceErrorLink?
    let onToggleChrome: () -> Void
    let onOpenURL: (String) -> Void
    let onOpenImage: (String, [String: String]) -> Void
    let onPlayMedia: (String, [String: String]) -> Void

    @State private var visibleId: String?

    private static let topAnchor = "forum-page-top"

    var body: some View {
        switch session.phase {
        case .loading:
            ForumNewsStatusView(state: .loading, style: style, presentingLink: $presentingErrorLink, onRetry: session.retry)
                .contentShape(Rectangle())
                .onTapGesture(perform: onToggleChrome)
        case .failed(let message, let link):
            ForumNewsStatusView(state: .failed(message: message, link: link), style: style,
                                presentingLink: $presentingErrorLink, onRetry: session.retry)
        case .loaded:
            posts
        }
    }

    private var posts: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: topInset).id(Self.topAnchor)
                    ForEach(Array(session.items.enumerated()), id: \.element.id) { index, item in
                        if index > 0 {
                            Divider().overlay(style.secondaryColor.opacity(0.25))
                        }
                        ForumPostCard(
                            item: item,
                            style: style,
                            translator: translator,
                            onOpenURL: onOpenURL,
                            onOpenImage: onOpenImage,
                            onPlayMedia: onPlayMedia
                        )
                        .id(item.id)
                    }
                    if session.items.isEmpty {
                        Text("Trang này không có bài nào.")
                            .font(.subheadline)
                            .foregroundColor(style.secondaryColor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                    }
                    Text(session.hasNext ? "Hết trang \(session.pageIndex + 1)" : "Hết chủ đề")
                        .font(.footnote)
                        .foregroundColor(style.secondaryColor)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                    Color.clear.frame(height: bottomInset)
                }
                .scrollTargetLayout()
                .padding(.horizontal, HeaderMetrics.horizontalMargin)
                .contentShape(Rectangle())
                .onTapGesture(perform: onToggleChrome)
            }
            .scrollPosition(id: $visibleId, anchor: .top)
            .onChange(of: visibleId) { _, id in session.noteVisibleItem(id) }
            .onChange(of: session.pageGeneration) { _, _ in proxy.scrollTo(Self.topAnchor, anchor: .top) }
            .task(id: session.scrollTarget) {
                guard let target = session.scrollTarget else { return }
                try? await Task.sleep(nanoseconds: 150_000_000)
                proxy.scrollTo(target, anchor: .top)
                session.consumeScrollTarget()
            }
        }
    }
}
