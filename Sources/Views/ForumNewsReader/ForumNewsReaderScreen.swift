import SwiftData
import SwiftUI

/// Màn đọc chủ đề diễn đàn / bài báo (plan `2026-12-10-plan-forum-news-extension.md` đợt D, mockup F3 / F4 / F5 đã duyệt;
/// anh Bửu: "kiểu giống reader"). Mở từ item danh sách (`ForumNewsReaderPresenter`, UIKit toàn màn) hoặc từ Kệ / Lịch
/// sử (`BookContentDestination`).
///
/// - Nền, phông, cỡ chữ, giãn dòng = cài đặt chữ của Reader (`@AppStorage` chung khoá với `ReaderView`).
/// - Header tự dựng (`ForumNewsReaderHeader`). Chủ đề **cuộn vô hạn** qua các trang (1.3.1273 — thanh dưới ‹ Trang trước
///   · ☰ · Trang sau › đã bỏ); danh sách trang (nhảy trang) ở ngăn kéo ⋯. Chạm vùng chữ ⇒ ẩn / hiện header (nội dung
///   không đổi chỗ — lề trên giữ cố định).
/// - Dịch: `ForumNewsTextTranslator` (ba cấp, bộ dịch tiện ích); chạm đúp một khối ⇒ chữ gốc.
/// - Bôi đen (1.3.1286): nhấn giữ chữ ⇒ bong bóng một hàng Copy · Dịch · Tìm (`+Selection`, `ForumNewsSelectionMenu`);
///   khối chữ đọc `textSelection` từ môi trường.
/// - Lịch sử / tiến độ: phiên (`ForumThreadSession` / `NewsArticleSession`); vào nền ⇒ ghi ngay.
struct ForumNewsReaderScreen: View {
    let request: ForumNewsReaderRequest
    /// Đóng màn khi trình bày bằng UIKit; `nil` ⇒ `dismiss()` (màn của router).
    let onClose: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("readerFontSize") var fontSize: Double = 20.0
    @AppStorage("readerLineSpacing") var lineSpacing: Double = 10.0
    @AppStorage("readerFontFamily") var fontFamily: ReaderFontFamily = .georgia
    @AppStorage("readerSelectedTheme") var theme: ReaderTheme = .dark

    @State var thread: ForumThreadSession?
    @State var news: NewsArticleSession?
    @State var translator: ForumNewsTextTranslator?
    @State var bookId = ""
    @State var bookExists = false
    @State var isOnShelf = false
    @State var showsChrome = true
    @State var showingMenu = false
    @State var showingSettings = false
    @State var showingDictionary = false
    @State var showingPageList = false
    @State var isTranslationEnabled = false
    @State var browserLink: SourceErrorLink?
    @State var errorLink: SourceErrorLink?
    @State var imageTarget: ForumNewsMediaTarget?
    @State var mediaTarget: ForumNewsMediaTarget?
    @State var commentsTarget: ForumNewsCommentsTarget?
    /// Vùng bôi đen trong bài (`RichSelectableText` báo lên, bong bóng đọc).
    @State var textSelection = RichTextSelectionController()
    /// Panel Dịch của vùng bôi đen (`+Selection`).
    @State var definitionRequest: ComicDefinitionSheet.Request?
    /// Sheet Thêm từ phiên âm / Thêm thay thế TTS của vùng bôi đen (`+Selection`, 1.3.1291) — chữ đang bôi đen lúc bấm.
    /// Tô câu + cuộn theo TTS đang đọc chủ đề / bài này (`+Listen`, 1.3.1291).
    @State var ttsFollower = ForumNewsTTSFollower()
    @State var showingPhonemeSheet = false
    @State var showingReplacementSheet = false
    @State var selectionSheetText = ""

    var style: RichContentStyle {
        RichContentStyle(
            fontSize: CGFloat(fontSize),
            lineSpacing: CGFloat(lineSpacing) * 0.6,
            fontName: fontFamily.fontName,
            textColor: theme.textColor,
            secondaryColor: theme.textColor.opacity(0.6),
            cardColor: theme.textColor.opacity(theme == .dark ? 0.1 : 0.07),
            linkColor: .accentColor
        )
    }

    var isChineseSourceHint: Bool? { ComicTranslationStatus.chineseSourceHint(packageId: request.packageId) }

    var body: some View {
        withOverlays(withSelectionSheets(mainStack))
    }

    private var mainStack: some View {
        ZStack(alignment: .top) {
            theme.backgroundColor.ignoresSafeArea()
            content
                .environment(textSelection)
                // Người đọc tự kéo ⇒ thôi cuộn theo câu TTS (vẫn tô) — như Reader.
                .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { _ in ttsFollower.isFollowing = false })
            if showsChrome {
                header.transition(.move(edge: .top).combined(with: .opacity))
            }
            listenButton
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            selectionMenu
        }
        .animation(.easeInOut(duration: 0.2), value: showsChrome)
        .preferredColorScheme(theme == .dark ? .dark : .light)
        .statusBarHidden(!showsChrome)
        .task { prepare() }
        .onChange(of: translator?.syncKey) { _, _ in syncTranslation() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { flushProgress() }
        }
        .onChange(of: thread?.phase) { _, _ in refreshBook() }
        .onChange(of: news?.phase) { _, _ in refreshBook() }
        // Sách được tạo **sau** khi trang hiện (`recordOpen`) ⇒ tra lại để bật nút kệ ngay lần mở đầu.
        .onChange(of: thread?.bookExists) { _, _ in refreshBook() }
        .onChange(of: news?.bookExists) { _, _ in refreshBook() }
        .onDisappear {
            flushProgress()
            ttsFollower.stop()
        }
        .onAppear { startFollowingTTS() }
        .onChange(of: bookId) { _, _ in startFollowingTTS() }
        .onChange(of: theme) { _, _ in applyTTSHighlightStyle() }
    }

    @ViewBuilder
    private var content: some View {
        if let translator, let thread {
            ForumThreadContentView(
                session: thread, style: style, translator: translator,
                topInset: ForumNewsReaderHeader.height + 4, bottomInset: 24,
                presentingErrorLink: $errorLink,
                onToggleChrome: toggleChrome, onOpenURL: openURL,
                onOpenImage: { imageTarget = ForumNewsMediaTarget(url: $0, headers: $1) },
                onPlayMedia: { mediaTarget = ForumNewsMediaTarget(url: $0, headers: $1) }
            )
        } else if let translator, let news {
            NewsArticleContentView(
                session: news, style: style, translator: translator,
                topInset: ForumNewsReaderHeader.height + 4,
                presentingErrorLink: $errorLink,
                onToggleChrome: toggleChrome, onOpenURL: openURL,
                onOpenImage: { imageTarget = ForumNewsMediaTarget(url: $0, headers: $1) },
                onPlayMedia: { mediaTarget = ForumNewsMediaTarget(url: $0, headers: $1) },
                onOpenComments: { commentsTarget = ForumNewsCommentsTarget(comment: $0) }
            )
        } else {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var header: some View {
        ForumNewsReaderHeader(
            title: headerTitle,
            subtitle: thread?.pageTitle ?? "",
            theme: theme,
            bookId: bookId,
            packageId: request.packageId,
            sourceName: request.sourceName,
            isChineseSourceHint: isChineseSourceHint,
            isOnShelf: isOnShelf,
            canToggleShelf: bookExists,
            onClose: close,
            onToggleShelf: toggleShelf,
            onOpenMenu: { showingMenu = true }
        )
    }

    /// Chủ đề: tên chủ đề (bỏ thẻ `<tag>`); bài báo: tên nguồn (`source_name`, không có thì tên tiện ích).
    private var headerTitle: String {
        guard let translator else { return "" }
        if request.kind == .news {
            let source = news?.article?.sourceName ?? ""
            return translator.metaText(source.isEmpty ? request.sourceName : source)
        }
        return translator.metaText(ThreadTitleTagParser.plainTitle(request.title ?? ""))
    }

    // MARK: - Dựng phiên

    private func prepare() {
        guard translator == nil else { return }
        let book = findBook()
        let resolvedId = book?.bookId ?? VideoWatchRequest.resolveBookId(
            matchedBookId: nil, preferredBookId: request.bookId.isEmpty ? nil : request.bookId,
            packageId: request.packageId, detailUrl: request.detailUrl, bookExists: { _ in false }
        )
        bookId = resolvedId
        bookExists = book != nil
        isOnShelf = book?.isOnShelf ?? false
        var effective = request
        effective.bookId = resolvedId
        if effective.title?.isEmpty ?? true { effective.title = book?.title }
        if effective.startPageIndex == nil, let book { effective.startPageIndex = book.currentChapterIndex }
        if effective.startPostIndex == nil, let book { effective.startPostIndex = book.currentChapterPage }
        let textTranslator = ForumNewsTextTranslator(bookId: resolvedId, packageId: request.packageId,
                                                     isChineseSourceHint: isChineseSourceHint)
        textTranslator.sync()
        translator = textTranslator
        syncTranslation()
        if request.kind == .news {
            let session = NewsArticleSession(request: effective, bookId: resolvedId, bookExists: bookExists)
            news = session
            session.start()
        } else {
            let session = ForumThreadSession(request: effective, bookId: resolvedId, bookExists: bookExists)
            thread = session
            session.start()
        }
        AppLogger.shared.log("📰 [ForumNews] Mở màn đọc \(request.kind == .news ? "bài báo" : "chủ đề") (có sách: \(bookExists))")
    }

    /// Sách cùng (tiện ích, link) — chỉ đọc; mọi ghi đi `ForumNewsLibraryRecorder` / `BookTransactionCoordinator`.
    func findBook() -> Book? {
        if !request.bookId.isEmpty {
            let target = request.bookId
            var descriptor = FetchDescriptor<Book>(predicate: #Predicate<Book> { $0.bookId == target })
            descriptor.fetchLimit = 1
            if let book = (try? modelContext.fetch(descriptor))?.first { return book }
        }
        return VideoWatchRequest.findBook(packageId: request.packageId, detailUrl: request.detailUrl, in: modelContext)
    }

    /// Sau khi trang / bài tải xong (phiên đã tạo sách lịch sử) ⇒ đọc lại trạng thái kệ.
    private func refreshBook() {
        guard !bookId.isEmpty else { return }
        let target = bookId
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate<Book> { $0.bookId == target })
        descriptor.fetchLimit = 1
        let book = (try? modelContext.fetch(descriptor))?.first
        bookExists = book != nil
        isOnShelf = book?.isOnShelf ?? false
    }

    func syncTranslation() {
        translator?.sync()
        isTranslationEnabled = translator?.contentOptions.translates ?? false
    }

    // MARK: - Thao tác

    func close() {
        flushProgress()
        if let onClose { onClose() } else { dismiss() }
    }

    private func toggleChrome() {
        showsChrome.toggle()
    }

    func flushProgress() {
        thread?.flushProgress()
        news?.flushProgress()
    }

    func openURL(_ url: String) {
        browserLink = SourceErrorLink(url: url, origin: .input, host: request.host)
    }

    private func toggleShelf() {
        refreshBook()
        guard bookExists else { return }
        let target = !isOnShelf
        let result = target
            ? BookTransactionCoordinator.shared.setOnShelf(bookId: bookId, isOnShelf: true, in: modelContext)
            : BookTransactionCoordinator.shared.removeFromShelf(bookId: bookId, in: modelContext)
        switch result {
        case .success:
            isOnShelf = target
            ToastManager.shared.show(message: target ? "Đã thêm vào kệ" : "Đã bỏ khỏi kệ", type: .success)
        case .failure(let error):
            ToastManager.shared.show(message: "Không đổi được kệ: \(error.localizedDescription)", type: .error)
        }
    }
}
