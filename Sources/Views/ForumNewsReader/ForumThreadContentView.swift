import SwiftUI

/// Nội dung chủ đề (mockup F3), **cuộn vô hạn** (1.3.1273): bài của mọi trang đã tải xếp dọc liền nhau, vạch ngăn mảnh giữa
/// hai bài, sang trang mới thì một vạch có nhãn "Trang N". **Dàn phẳng** (đợt tái cấu trúc ảnh / video, kế hoạch 2026-12-15
/// mục 8): mỗi bài là nhiều hàng của một `LazyVStack` — đầu bài (`ForumPostHeaderRow`), từng khối (`RichBlockView`, chạm đúp
/// đổi gốc / bản dịch theo hàng), cuối bài (`ForumPostFooterRow`) — theo `session.rows`; `scrollPosition` giữ đúng **khối**
/// đầu màn hình (trước đây cả bài một hàng ⇒ ảnh trong bài đổi cỡ đẩy phần dưới bài trôi), hàng dựng / gỡ theo khối thay vì
/// cả bài dài. Gần cuối ⇒ `session.rowAppeared` (theo bài chứa hàng) nối trang kế trước; chân danh
/// sách là `LoadMoreFooter` (vòng xoay / "Thử lại") hoặc "Hết chủ đề". Dãy không bắt đầu từ trang 1 ⇒ trang trước tự tải khi
/// vài bài đầu dãy hiện (`session.itemAppeared`, mỗi lần một trang), hàng đầu dãy chỉ là vòng xoay / nút (lỗi ⇒ "Thử lại").
/// Chèn trang trước ⇒ `ForumPrependScrollKeeper` bù offset theo `session.prependToken` (1.3.1289, anh Bửu: "vẫn còn giật khi
/// cuộn lên đầu" — `scrollPosition` một mình không giữ được chỗ, nhất là khi vừa lướt mạnh chạm đầu). Hàng đầu màn hình
/// (`scrollPosition`, chỉ hàng của bài là đích cuộn: lề dưới header là `contentMargins`, hàng đầu dãy nằm ngoài
/// `scrollTargetLayout`) ⇒ `session.noteVisibleRow` ⇒ bài chứa nó (trang đang đọc + tiến độ, vẫn theo bài). Trên cùng
/// phần đã tải là khối **tên chủ đề đầy đủ** (`titleBlock`, 1.3.1290 — anh Bửu: tên trên header "không thấy được", chọn
/// phương án A ở mockup; header vẫn một dòng, cắt đuôi).
/// `session.scrollTarget` (mở lại từ Kệ, nhảy tới trang đã tải) ⇒ cuộn tới bài đó. Chạm vùng chữ ⇒ `onToggleChrome`.
/// Ảnh / video trong bài có khung cỡ cố định (`RichMediaFrame`) — cùng với hàng theo khối, thay bộ neo khung video 1.3.1296
/// (`RichInlineVideoAnchor`, bù `contentOffset` khi ảnh phía trên video trong cùng bài tải xong — đã gỡ).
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

    /// Id hàng đầu màn hình (`ForumThreadRow.id`).
    @State private var visibleId: String?
    /// Hàng khối đang hiện chữ gốc (chạm đúp — `RichContentView.OriginalToggle`), theo id hàng.
    @State private var originalRows: Set<String> = []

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
                // Hàng đầu dãy nằm **ngoài** `scrollTargetLayout`: chỉ hàng của bài là đích cuộn ⇒ ở sát đầu, "hàng đầu màn
                // hình" vẫn là hàng của bài thật, chèn trang trước thì nó đứng yên, hàng đầu dãy trôi lên khỏi màn.
                VStack(alignment: .leading, spacing: 0) {
                    titleBlock
                    if session.canLoadPrevious {
                        previousRow
                    }
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(session.rows) { row in
                            rowView(row)
                                .environment(\.richQuoteReveal, RichQuoteRevealAction { revealRowTop(row.id, proxy: proxy) })
                                .padding(.bottom, row.closesPost ? 14 : 0)
                                .id(row.id)
                                .onAppear { session.rowAppeared(row.id) }
                        }
                        if session.items.isEmpty && !session.canLoadNext {
                            Text("Chủ đề này không có bài nào.")
                                .font(.subheadline)
                                .foregroundColor(style.secondaryColor)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 40)
                        } else if session.showsOnlyOP && session.rows.isEmpty && !session.items.isEmpty {
                            onlyOPEmptyHint
                        }
                        footer
                        Color.clear.frame(height: bottomInset)
                    }
                    .scrollTargetLayout()
                }
                .padding(.horizontal, HeaderMetrics.horizontalMargin)
                .background(ForumPrependScrollKeeper(token: session.prependToken))
                .contentShape(Rectangle())
                .onTapGesture(perform: onToggleChrome)
                // Link trong chữ ⇒ trình duyệt của màn (trước do `RichContentView` của từng bài đặt).
                .environment(\.openURL, OpenURLAction { url in
                    onOpenURL(url.absoluteString)
                    return .handled
                })
            }
            .contentMargins(.top, topInset, for: .scrollContent)
            .scrollPosition(id: $visibleId, anchor: .top)
            .trackingRichInlineVideoScroll()
            .onChange(of: visibleId) { old, id in
                session.noteVisibleRow(id)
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

    /// Thu gọn trích dẫn dài (`RichQuoteBlockView`) mà hàng chứa nó là hàng đầu màn hình — đầu hàng đã trôi lên khỏi vùng
    /// đọc ⇒ cuộn đầu hàng về dưới header trước khi gập (không thì phần co lại nằm trên màn, mất chỗ đọc). Hàng khác đầu nó
    /// đang trên màn ⇒ không cuộn.
    private func revealRowTop(_ rowId: String, proxy: ScrollViewProxy) {
        guard visibleId == rowId else { return }
        AppLogger.shared.log("📜 [ForumScroll] Thu gọn trích dẫn ⇒ cuộn về đầu hàng \(rowId)")
        proxy.scrollTo(rowId, anchor: .top)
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

    // MARK: - Hàng

    /// Một hàng của bài: đầu bài, một khối nội dung (lề trên như khoảng cách khối của `RichContentView`; khối đầu cách đầu bài
    /// như thẻ bài cũ), cuối bài.
    @ViewBuilder
    private func rowView(_ row: ForumThreadRow) -> some View {
        let item = row.item
        switch row.kind {
        case .header(let separator):
            ForumPostHeaderRow(item: item, separator: separator, totalPages: session.totalPages, style: style,
                               translator: translator, onTapReply: { jumpToReplyTarget(of: item) })
        case .block(let index):
            let block = item.blocks[index]
            RichBlockView(
                block: block,
                style: style,
                headers: item.post.headers,
                translate: translator.contentText,
                showsOriginal: originalRows.contains(row.id),
                blockKey: "\(item.id)#\(index)",
                onOpenURL: onOpenURL,
                onOpenImage: { onOpenImage($0, item.post.headers) },
                onPlayMedia: { onPlayMedia($0, item.post.headers) }
            )
            .modifier(RichContentView.OriginalToggle(isEnabled: RichContentView.isTextBlock(block)) {
                if originalRows.remove(row.id) == nil { originalRows.insert(row.id) }
            })
            .padding(.top, index == 0 ? 10 : style.fontSize * 0.7)
        case .footer:
            ForumPostFooterRow(item: item, style: style, translator: translator, onOpenURL: onOpenURL,
                               onOpenImage: onOpenImage, onPlayMedia: onPlayMedia)
                .padding(.top, 10)
        }
    }

    private func pageLabel(_ pageIndex: Int) -> String {
        ForumPostHeaderRow.pageLabel(pageIndex, totalPages: session.totalPages)
    }

    /// "↪ trả lời #tầng": bài gốc đã tải ⇒ cuộn tới (`session.scrollTarget`); không ⇒ toast.
    private func jumpToReplyTarget(of item: ForumThreadSession.PostItem) {
        switch session.jumpToReplyTarget(of: item) {
        case .scrolled:
            break
        case .hidden:
            ToastManager.shared.show(message: "Bài gốc đang ẩn (chỉ xem chủ thớt)", recordsInInbox: false)
        case .notLoaded:
            ToastManager.shared.show(message: "Bài ở trang khác", recordsInInbox: false)
        }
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
        } else if session.canLoadNext && session.scanPaused {
            scanPausedRow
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

    /// Chỉ xem chủ thớt mà nhiều trang liền không có bài chủ thớt ⇒ thôi tự nối (`session.scanPaused`), chờ bấm.
    private var scanPausedRow: some View {
        HStack(spacing: 6) {
            Text("Đã quét tới trang \(session.lastLoadedPage + 1)")
                .foregroundColor(style.secondaryColor)
            Text("·")
                .foregroundColor(style.secondaryColor)
            Button("Tải thêm") { session.loadNext(userInitiated: true) }
                .foregroundColor(style.linkColor)
                .buttonStyle(.plain)
        }
        .font(.footnote.weight(.semibold))
        .frame(maxWidth: .infinity)
        .frame(height: 44)
        .padding(.vertical, 12)
    }

    /// Chỉ xem chủ thớt mà các trang đã tải không có bài nào được đánh dấu chủ thớt (`is_op`).
    private var onlyOPEmptyHint: some View {
        Text("Các trang đã tải chưa có bài nào được đánh dấu chủ thớt — nguồn có thể không ghi chủ thớt.")
            .font(.subheadline)
            .foregroundColor(style.secondaryColor)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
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
