import SwiftUI

/// Nội dung chủ đề (mockup F3), **cuộn vô hạn** (1.3.1273): bài của mọi trang đã tải xếp dọc liền nhau, vạch ngăn mảnh giữa
/// hai bài, sang trang mới thì một vạch có nhãn "Trang N". Gần cuối ⇒ `session.itemAppeared` nối trang kế trước; chân danh
/// sách là `LoadMoreFooter` (vòng xoay / "Thử lại") hoặc "Hết chủ đề". Dãy không bắt đầu từ trang 1 ⇒ trang trước tự tải khi
/// vài bài đầu dãy hiện (`session.itemAppeared`, mỗi lần một trang), hàng đầu dãy chỉ là vòng xoay / nút (lỗi ⇒ "Thử lại").
/// Chèn trang trước ⇒ `ForumPrependScrollKeeper` bù offset theo `session.prependToken` (1.3.1289, anh Bửu: "vẫn còn giật khi
/// cuộn lên đầu" — `scrollPosition` một mình không giữ được chỗ, nhất là khi vừa lướt mạnh chạm đầu). Bài đầu màn hình
/// (`scrollPosition`, chỉ bài là đích cuộn: lề dưới header là `contentMargins`, hàng đầu dãy nằm ngoài `scrollTargetLayout`) ⇒
/// `session.noteVisibleItem` (trang đang đọc + tiến độ). Trên cùng phần đã tải là khối **tên chủ đề đầy đủ** (`titleBlock`,
/// 1.3.1290 — anh Bửu: tên trên header "không thấy được", chọn phương án A ở mockup; header vẫn một dòng, cắt đuôi).
/// `session.scrollTarget` (mở lại từ Kệ, nhảy tới trang đã tải) ⇒ cuộn tới bài đó. Chạm vùng chữ ⇒ `onToggleChrome`.
/// Video phát tại chỗ đứng yên khi ảnh phía trên trong cùng bài tải xong (`richInlineVideoContent()` ⇒
/// `RichInlineVideoAnchor`, 1.3.1296 — `scrollPosition` chỉ giữ đầu bài).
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
                // Hàng đầu dãy nằm **ngoài** `scrollTargetLayout`: chỉ bài là đích cuộn ⇒ ở sát đầu, "bài đầu màn hình" vẫn là bài
                // thật, chèn trang trước thì bài đó đứng yên, hàng trôi lên khỏi màn.
                VStack(alignment: .leading, spacing: 0) {
                    titleBlock
                    if session.canLoadPrevious {
                        previousRow
                    }
                    LazyVStack(alignment: .leading, spacing: 0) {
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
                }
                .padding(.horizontal, HeaderMetrics.horizontalMargin)
                .richInlineVideoContent()
                .background(ForumPrependScrollKeeper(token: session.prependToken))
                .contentShape(Rectangle())
                .onTapGesture(perform: onToggleChrome)
            }
            .contentMargins(.top, topInset, for: .scrollContent)
            .scrollPosition(id: $visibleId, anchor: .top)
            .trackingRichInlineVideoScroll()
            .onChange(of: visibleId) { old, id in
                session.noteVisibleItem(id)
                RichInlinePlaybackCenter.shared.noteHostTopItemChanged(from: old, to: id)
            }
            .task(id: session.scrollTarget) {
                guard let target = session.scrollTarget else { return }
                try? await Task.sleep(nanoseconds: 150_000_000)
                AppLogger.shared.log("📜 [ForumScroll] Cuộn tới bài \(target) (mở lại / nhảy trang / theo câu TTS)")
                proxy.scrollTo(target, anchor: .top)
                session.consumeScrollTarget()
            }
        }
    }

    /// Tên chủ đề đầy đủ (nhiều dòng, bỏ thẻ `<tag>`, dịch như tên trên header) + "nguồn · N trang" — như đầu bài báo
    /// (`NewsArticleContentView.heading`). Nằm ngoài `scrollTargetLayout` như hàng đầu dãy; chèn trang trước thì nó vẫn ở
    /// trên cùng phần đã tải (bù offset giữ chỗ đọc).
    @ViewBuilder
    private var titleBlock: some View {
        let title = translator.metaText(ThreadTitleTagParser.plainTitle(session.request.title ?? ""))
        if !title.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(style.font(scale: 1.3, weight: .bold))
                    .foregroundColor(style.textColor)
                    .fixedSize(horizontal: false, vertical: true)
                if !titleCaption.isEmpty {
                    Text(titleCaption)
                        .font(.footnote)
                        .foregroundColor(style.secondaryColor)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 12)
            .overlay(alignment: .bottom) { Divider().overlay(style.secondaryColor.opacity(0.25)) }
        }
    }

    /// "tên nguồn · 12 trang" — bỏ phần nào không có.
    private var titleCaption: String {
        var parts: [String] = []
        let source = session.request.sourceName
        if !source.isEmpty { parts.append(translator.metaText(source)) }
        if let total = session.totalPages, total > 0 { parts.append("\(total) trang") }
        return parts.joined(separator: " · ")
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

    /// Hàng đầu khi dãy không bắt đầu từ trang 1: trang trước tự tải theo bài đầu dãy (`itemAppeared`), hàng này **không** tự
    /// tải — nó đổi qua lại vòng xoay / nút mỗi lần tải xong, `onAppear` bắn lại ⇒ tải dây chuyền (lỗi của 1.3.1288). Nút cho
    /// lần tự tải bị bỏ qua và "Thử lại" khi lỗi.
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
