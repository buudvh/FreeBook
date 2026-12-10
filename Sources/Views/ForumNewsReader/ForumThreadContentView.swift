import SwiftUI

/// Nội dung chủ đề (mockup F3), **cuộn vô hạn** (1.3.1273): bài của mọi trang đã tải xếp dọc liền nhau, vạch ngăn mảnh giữa
/// hai bài, sang trang mới thì một vạch có nhãn "Trang N". Gần cuối ⇒ `session.itemAppeared` nối trang kế trước; chân danh
/// sách là `LoadMoreFooter` (vòng xoay / "Thử lại") hoặc "Hết chủ đề". Dãy không bắt đầu từ trang 1 ⇒ hàng "Tải trang trước"
/// ở đầu (bấm mới tải). Bài đầu màn hình (`scrollPosition`) ⇒ `session.noteVisibleItem` (trang đang đọc + tiến độ); dựng lại
/// dãy (`pageGeneration`) ⇒ cuộn về đầu; `session.scrollTarget` (mở lại từ Kệ, nhảy tới trang đã tải, giữ chỗ sau khi chèn
/// trang trước) ⇒ cuộn tới bài đó. Chạm vùng chữ ⇒ `onToggleChrome` (ẩn / hiện header).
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
                    if session.canLoadPrevious {
                        previousRow
                    }
                    let items = session.items
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        if index > 0 {
                            if items[index - 1].pageIndex != item.pageIndex {
                                pageDivider(item.pageIndex)
                            } else {
                                Divider().overlay(style.secondaryColor.opacity(0.25))
                            }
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
                        .onAppear { session.itemAppeared(item.id) }
                    }
                    if items.isEmpty && !session.canLoadNext {
                        Text("Chủ đề này không có bài nào.")
                            .font(.subheadline)
                            .foregroundColor(style.secondaryColor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                    }
                    footer
                    Color.clear.frame(height: bottomInset)
                }
                .scrollTargetLayout()
                .padding(.horizontal, HeaderMetrics.horizontalMargin)
                .contentShape(Rectangle())
                .onTapGesture(perform: onToggleChrome)
            }
            .scrollPosition(id: $visibleId, anchor: .top)
            .trackingRichInlineVideoScroll()
            .onChange(of: visibleId) { old, id in
                session.noteVisibleItem(id)
                RichInlinePlaybackCenter.shared.noteHostTopItemChanged(from: old, to: id)
            }
            .onChange(of: session.pageGeneration) { _, _ in proxy.scrollTo(Self.topAnchor, anchor: .top) }
            .task(id: session.scrollTarget) {
                guard let target = session.scrollTarget else { return }
                try? await Task.sleep(nanoseconds: 150_000_000)
                proxy.scrollTo(target, anchor: .top)
                session.consumeScrollTarget()
            }
        }
    }

    /// Vạch ngăn đầu một trang mới: "──── Trang N ────".
    private func pageDivider(_ pageIndex: Int) -> some View {
        HStack(spacing: 10) {
            line
            Text(pageLabel(pageIndex))
                .font(.caption.weight(.semibold))
                .foregroundColor(style.secondaryColor)
                .fixedSize()
            line
        }
        .padding(.vertical, 12)
    }

    private var line: some View {
        Rectangle()
            .fill(style.secondaryColor.opacity(0.3))
            .frame(height: 1)
    }

    private func pageLabel(_ pageIndex: Int) -> String {
        if let total = session.totalPages { return "Trang \(pageIndex + 1)/\(total)" }
        return "Trang \(pageIndex + 1)"
    }

    /// Hàng đầu khi dãy không bắt đầu từ trang 1: bấm ⇒ chèn trang trước lên trên (giữ chỗ đang đọc).
    @ViewBuilder
    private var previousRow: some View {
        let previous = session.firstLoadedPage - 1
        Group {
            switch session.previousState {
            case .loading:
                ProgressView()
                    .tint(style.secondaryColor)
                    .frame(height: 44)
            case .idle, .failed:
                Button { session.loadPrevious() } label: {
                    Label(previousTitle(previous), systemImage: "arrow.up")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(style.linkColor)
                        .frame(height: 44)
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 4)
    }

    private func previousTitle(_ previous: Int) -> String {
        if case .failed = session.previousState { return "Không tải được trang \(previous + 1) — Thử lại" }
        return "Tải trang trước (\(pageLabel(previous)))"
    }

    @ViewBuilder
    private var footer: some View {
        if session.canLoadNext && nextFailed {
            failedNextRow
        } else if session.canLoadNext {
            LoadMoreFooter(
                phase: .loading,
                token: session.items.count,
                onAppear: { session.loadNext() },
                onRetry: { session.retryNext() }
            )
            .padding(.vertical, 12)
        } else if !session.items.isEmpty {
            Text("Hết chủ đề")
                .font(.footnote)
                .foregroundColor(style.secondaryColor)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
        }
    }

    private var nextFailed: Bool {
        if case .failed = session.nextState { return true }
        return false
    }

    /// Nối trang kế lỗi: bài đã tải giữ nguyên; "Thử lại" + "Mở link lỗi" (trang chặn Cloudflare / captcha — đóng trình
    /// duyệt ⇒ màn gọi `session.retry()` ⇒ nối lại).
    private var failedNextRow: some View {
        VStack(spacing: 8) {
            Text("Không tải được trang \(session.lastLoadedPage + 2)")
                .font(.footnote)
                .foregroundStyle(.red)
            HStack(spacing: 10) {
                Button { session.retryNext() } label: {
                    Label("Thử lại", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                ErrorLinkButton(link: session.edgeErrorLink, presenting: $presentingErrorLink, style: .bordered)
            }
            .font(.footnote.weight(.semibold))
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }
}
