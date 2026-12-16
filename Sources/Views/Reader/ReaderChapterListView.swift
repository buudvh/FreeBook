import SwiftUI
import SwiftData

public struct ReaderChapterListView: View {
    public let bookId: String
    public let bookTitle: String?
    public let bookAuthor: String?
    public let bookCoverUrl: String?
    public let bookDetailUrl: String?
    public let localBook: Book?
    public let ext: Extension?
    public let currentChapterIndex: Int
    /// Tên chương đang đọc như đầu trang Reader (đã dịch) — chữ của viên "về chương đang đọc" (`+List`, 2026-12-10).
    let currentChapterTitle: String
    public let isPresented: Bool
    public let isTranslationEnabled: Bool
    public let shouldConvertTraditionalToSimplified: Bool
    public let theme: ReaderTheme
    public let store: ReaderChapterListStore
    /// Tên chương (hàng) + tên truyện (đầu sheet) bằng tiện ích dịch — `nil` ⇒ chỉ bản QT / `title_trans` của worker.
    let titleTranslations: ReaderTitleTranslationStore?
    @Binding public var onlineChapters: [ChapterResult]
    public let isLocalTXTBook: Bool
    /// Chạm dấu trang / ghi chú (`+Annotations`): chương, link chương, id đoạn (-1 = đầu chương).
    public let onOpenAnnotation: ((Int, String, Int) -> Void)?
    public let onSelectChapter: (Int) -> Void
    public let onClose: () -> Void
    public let onLocalTOCRefreshed: ((LocalTOCRefreshResult) -> Void)?
    /// Chạm bìa: Reader đóng sheet này rồi đẩy Chi tiết truyện vào `NavigationStack` của nó (trang đẩy vào, toàn màn).
    public let onOpenBookDetail: (() -> Void)?
    /// `true` ngay trước khi mở trình duyệt "Mở link lỗi" của lượt cập nhật mục lục lỗi, `false` khi trình duyệt đóng —
    /// `fullScreenCover` mở từ sheet này làm `ReaderView` (nằm dưới sheet) chạy `onDisappear`; Reader dựa vào cờ này để
    /// không `shutdown` / không khởi động lại khi hiện lại (cùng khuôn với link lỗi tải chương).
    let onErrorLinkBrowserChange: ((Bool) -> Void)?

    public init(
        bookId: String,
        bookTitle: String?,
        bookAuthor: String?,
        bookCoverUrl: String?,
        bookDetailUrl: String?,
        localBook: Book?,
        ext: Extension?,
        currentChapterIndex: Int,
        currentChapterTitle: String = "",
        isPresented: Bool = true,
        isTranslationEnabled: Bool,
        shouldConvertTraditionalToSimplified: Bool = false,
        theme: ReaderTheme,
        store: ReaderChapterListStore,
        titleTranslations: ReaderTitleTranslationStore? = nil,
        onlineChapters: Binding<[ChapterResult]>,
        isLocalTXTBook: Bool = false,
        initialTab: ReaderChapterListTab = .chapters,
        onOpenAnnotation: ((Int, String, Int) -> Void)? = nil,
        onSelectChapter: @escaping (Int) -> Void,
        onClose: @escaping () -> Void,
        onLocalTOCRefreshed: ((LocalTOCRefreshResult) -> Void)? = nil,
        onOpenBookDetail: (() -> Void)? = nil,
        onErrorLinkBrowserChange: ((Bool) -> Void)? = nil
    ) {
        self.bookId = bookId
        self.bookTitle = bookTitle
        self.bookAuthor = bookAuthor
        self.bookCoverUrl = bookCoverUrl
        self.bookDetailUrl = bookDetailUrl
        self.localBook = localBook
        self.ext = ext
        self.currentChapterIndex = currentChapterIndex
        self.currentChapterTitle = currentChapterTitle
        self.isPresented = isPresented
        self.isTranslationEnabled = isTranslationEnabled
        self.shouldConvertTraditionalToSimplified = shouldConvertTraditionalToSimplified
        self.theme = theme
        self.store = store
        self.titleTranslations = titleTranslations
        self._onlineChapters = onlineChapters
        self.isLocalTXTBook = isLocalTXTBook
        self.onOpenAnnotation = onOpenAnnotation
        self._selectedTab = State(initialValue: initialTab)
        self.onSelectChapter = onSelectChapter
        self.onClose = onClose
        self.onLocalTOCRefreshed = onLocalTOCRefreshed
        self.onOpenBookDetail = onOpenBookDetail
        self.onErrorLinkBrowserChange = onErrorLinkBrowserChange
        // Danh sách là sheet dựng lại mỗi lần mở, còn store sống suốt phiên Reader: ô tìm lấy lại truy vấn đang áp.
        self._searchQuery = State(initialValue: store.activeSearchQuery)
    }

    @Environment(\.modelContext) internal var modelContext
    @State internal var searchQuery = ""
    /// Tab Mục lục / Dấu trang / Ghi chú (`+Annotations`, 1.3.1040).
    @State internal var selectedTab: ReaderChapterListTab = .chapters
    @State internal var editingNoteRequest: ReaderNoteEditorSheet.Request?
    @State internal var isUpdating = false
    @State internal var errorMessage = ""
    /// Link "Mở link lỗi" của lượt cập nhật mục lục lỗi (`+Refresh`) + link đang mở trong trình duyệt (`.errorLinkBrowser`).
    @State internal var tocErrorLink: SourceErrorLink?
    @State internal var openingErrorLink: SourceErrorLink?
    @State internal var isPositioningInitialChapter = true
    /// Hàng đang hiện của danh sách + hàng chương đang đọc có đang hiện không — viên "về chương đang đọc" chỉ hiện khi hàng
    /// đó đã khuất (`+List`, 1.3.1267); cờ chỉ chỗ đặt viên đọc ⇒ viên hiện / ẩn không dựng lại danh sách (1.3.1285).
    @State internal var visibleRows = ChapterTOCVisibleRows()
    @State internal var deferredVisiblePageTask: Task<Void, Never>? = nil
    /// Index **logic** của các chương đang tải lẻ — xem `ReaderChapterListView+Download.swift`.
    @State internal var downloadingChapterIndices: Set<Int> = []
    /// Mở `TaskOptionsSheet` của tác vụ **tải cả truyện** (cùng sheet với nhấn-giữ ở Kệ/Lịch sử).
    @State internal var showingDownloadOptions = false
    /// Màn "Chương đã tải" (nút 📁 ở header, `+Download`).
    @State internal var showingDownloadedChapters = false
    /// Luồng nút kệ — xem `ReaderChapterListView+Shelf.swift`.
    @State internal var collectionPickerBook: Book? = nil
    /// Công tắc "Hiện số thứ tự chương" — đọc một lần ở danh sách, hàng chỉ nhận bề rộng cột (`+List`).
    @AppStorage(ChapterOrdinalNumbering.showsOrdinalKey)
    internal var showsChapterOrdinal = ChapterOrdinalNumbering.showsOrdinalDefault

    /// Tên / tác giả ở đầu sheet: phồn → giản chạy cả khi tắt dịch, dịch theo ba cấp (1.3.846, `BookDisplayTranslation`).
    internal var metadataTitle: String {
        let original = firstNonempty(localBook?.title, bookTitle) ?? "Tàng Công Các"
        // Bộ dịch tiện ích ⇒ cùng bản với đầu trang Reader (`ReaderTitleTranslationStore.book`, 1.3.853).
        guard let book = titleTranslations?.book else { return BookDisplayTranslation.title(original, metadataTextOptions) }
        let quick = ChineseTextPipeline.meta(original, metadataTextOptions)
        return DisplayTextFormatter.titleCase(book.text(original, kind: .meta, quick: quick))
    }

    private var metadataAuthor: String {
        guard let original = firstNonempty(localBook?.author, bookAuthor) else {
            return ""
        }
        return DisplayTextFormatter.titleCase(BookDisplayTranslation.author(original, metadataTextOptions))
    }

    private var metadataTextOptions: ChineseTextPipeline.Options {
        .init(converts: shouldConvertTraditionalToSimplified, translates: isTranslationEnabled, dictionaryBookId: bookId)
    }

    private var metadataCoverUrl: String {
        firstNonempty(localBook?.coverUrl, bookCoverUrl) ?? ""
    }

    public var body: some View {
        ZStack {
            VStack(spacing: 0) {
                header

                // Panel Mục lục dùng chung với tab Mục lục của Chi tiết / comic, màu theo nền đọc. Chip Mục lục / Dấu trang /
                // Ghi chú ở đầu panel (1.3.1040) — truyện chưa có trong thư viện thì không có chip.
                VStack(spacing: 0) {
                    if showsAnnotationTabs {
                        annotationTabBar
                    }
                    switch selectedTab {
                    case .chapters:
                        ChapterTOCPanelHeader(
                            chapterCount: store.totalCount,
                            searchText: $searchQuery,
                            isAscending: store.isAscending,
                            palette: tocPalette,
                            // Thứ tự đọc thẳng từ store (sống suốt phiên Reader), không giữ bản sao trong view.
                            onToggleSort: { store.updateSortOrder(isAscending: !store.isAscending) }
                        ) {
                            // Cập nhật mục lục lỗi ⇒ nút đỏ gộp "↻ Lỗi | 🧭" trước nút sắp xếp (kiểu B, 1.3.1246); lý do ở toast.
                            if !errorMessage.isEmpty {
                                ReaderTOCRefreshErrorPill(
                                    theme: theme,
                                    link: tocErrorLink,
                                    onRetry: refreshChapters,
                                    onOpenLink: openErrorLink
                                )
                            }
                        }
                        chapterList
                    case .bookmarks:
                        bookmarkList
                    case .notes:
                        noteList
                    }
                }
                .chapterTOCPanel(tocPalette)

                if selectedTab == .chapters, canDownloadChapters {
                    downloadBar
                }
            }
            .background(theme.backgroundColor.ignoresSafeArea())
        }
        .accessibilityAction(.escape) {
            onClose()
        }
        .sheet(isPresented: $showingDownloadOptions) {
            Group {
                if let book = localBook {
                    TaskOptionsSheet(book: book, taskType: .download)
                }
            }
            .appGlassSheet()
        }
        .sheet(isPresented: $showingDownloadedChapters) { downloadedChaptersSheet }
        .shelfToggleFlow(collectionPickerBook: $collectionPickerBook)
        // Đóng trình duyệt ⇒ chép cookie, toast "Đang thử lại…", cập nhật lại mục lục (như "Tải lại lỗi" của Chi tiết).
        .errorLinkBrowser(link: $openingErrorLink, packageId: ext?.packageId ?? localBook?.extensionPackageId) {
            refreshChapters()
        }
        .onChange(of: openingErrorLink) { _, link in
            if link == nil { onErrorLinkBrowserChange?(false) }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("chapterTitlesDidRetranslate"))) { notification in
            guard let notifBookId = notification.userInfo?["bookId"] as? String, notifBookId == bookId else { return }
            store.reloadAllPages()
        }
    }

    private static let coverWidth: CGFloat = 86
    private static let coverHeight: CGFloat = 120

    /// Thanh kéo là của sheet hệ thống (`ReaderView.readerChapterListSheet`) — header không tự vẽ capsule hay bắt cử
    /// chỉ kéo nữa. Số chương và nút đảo thứ tự nằm ở đầu panel Mục lục (`ChapterTOCPanelHeader`), bìa không còn dải
    /// số chương; hàng nút dồn phải, sát đáy bìa.
    private var header: some View {
        VStack(spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                Button(action: { onOpenBookDetail?() }) {
                    BookCoverView(
                        bookId: bookId,
                        coverUrl: metadataCoverUrl,
                        width: Self.coverWidth,
                        height: Self.coverHeight,
                        host: localBook?.host,
                        extensionPackageId: ext?.packageId ?? localBook?.extensionPackageId ?? ""
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .disabled(bookDetailUrl == nil || ext == nil)

                VStack(alignment: .leading, spacing: 5) {
                    Text(metadataTitle)
                        .font(.headline)
                        .foregroundColor(theme.textColor)
                        .lineLimit(2)

                    if !metadataAuthor.isEmpty {
                        Text(metadataAuthor)
                            .font(.subheadline)
                            .foregroundColor(theme.textColor.opacity(0.72))
                            .lineLimit(1)
                    }

                    if isLocalTXTBook {
                        HStack(spacing: 4) {
                            Image(systemName: "puzzlepiece.extension")
                                .resizable()
                                .frame(width: 12, height: 12)
                                .foregroundColor(.secondary)
                            Text("Local")
                                .font(.caption2)
                                .fontWeight(.medium)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.secondary.opacity(0.12), in: Capsule())
                    } else if let ext, !ext.name.isEmpty {
                        HStack(spacing: 4) {
                            ExtensionIconView(localPath: ext.localPath, iconUrl: ext.iconUrl ?? "", size: 14)
                            Text(ext.name)
                                .font(.caption2)
                                .fontWeight(.medium)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.secondary.opacity(0.12), in: Capsule())
                    }

                    Spacer(minLength: 0)

                    HStack(spacing: 6) {
                        Spacer(minLength: 0)

                        HStack(spacing: 4) {
                            shelfToggleButton

                            downloadedChaptersButton

                            // Nút ngoài cùng canh icon vào lề (lưới header chung): truyện TXT trên máy không có nút
                            // cập nhật ⇒ nút dịch lại đứng cuối.
                            Button(action: retranslateChaptersAction) {
                                AppGlyph.translate.image(size: 14)
                                    .foregroundColor(.white)
                                    .frame(width: 32, height: 32, alignment: isLocalTXTBook ? .trailing : .center)
                            }
                            .accessibilityLabel("Dịch lại chương và mục lục")

                            if !isLocalTXTBook {
                                if isUpdating {
                                    ProgressView()
                                        .tint(theme.textColor)
                                        .frame(width: 32, height: 32, alignment: .trailing)
                                        .accessibilityLabel("Đang cập nhật mục lục")
                                } else {
                                    Button(action: refreshChapters) {
                                        Image(systemName: "arrow.clockwise")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(theme.textColor)
                                            .frame(width: 32, height: 32, alignment: .trailing)
                                    }
                                    .accessibilityLabel("Cập nhật mục lục")
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: Self.coverHeight, alignment: .topLeading)
            }
            // Cột chữ có `Spacer` dọc (đẩy hàng nút xuống đáy bìa): không cố định chiều cao thì header tham chiều cao
            // và chia đôi khoảng trống với `List` bên dưới.
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        // Chừa chỗ cho thanh kéo của sheet hệ thống.
        .padding(.top, 20)
        .padding(.bottom, 10)
        .background(theme.backgroundColor)
    }

    private func firstNonempty(_ primary: String?, _ fallback: String?) -> String? {
        for value in [primary, fallback] {
            let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !trimmed.isEmpty {
                return trimmed
            }
        }
        return nil
    }

    /// Màu panel Mục lục theo nền đọc — `ReaderChapterRowView` dựng cùng bảng màu từ `theme`.
    internal var tocPalette: ChapterTOCPalette { .reader(theme) }

    /// Báo Reader **trước** khi trình duyệt che màn (`onDisappear` của `ReaderView` chạy sau khi cover hiện xong).
    private func openErrorLink(_ link: SourceErrorLink) {
        onErrorLinkBrowserChange?(true)
        openingErrorLink = link
    }

    private func retranslateChaptersAction() {
        if let book = localBook {
            BookActionRunner.retranslateChapterTitles(for: book)
        }
        store.updateTranslation(
            isTranslationEnabled: isTranslationEnabled,
            shouldConvertTraditionalToSimplified: shouldConvertTraditionalToSimplified
        )
        NotificationCenter.default.post(
            name: .translationDictionariesDidUpdate,
            object: nil,
            userInfo: ["bookId": bookId, "scope": DictionaryInvalidationScope.globalReload]
        )
    }
}
