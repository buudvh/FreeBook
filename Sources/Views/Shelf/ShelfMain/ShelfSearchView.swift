import SwiftUI
import SwiftData

/// Màn hình tìm kiếm sách trong Kệ sách + Lịch sử, được push từ nút search trên
/// `ShelfView`. Dùng chung lịch sử tìm kiếm (`search_history`) với màn hình Tìm Kiếm.
/// Bấm vào kết quả sẽ mở ReaderView. Chỉ tìm theo **tên truyện** (gốc + bản dịch).
///
/// Nhấn giữ một kết quả mở `BookActionSheet` **y như Kệ sách**: cùng sheet, cùng
/// `BookActionRunner`, cùng bộ sheet/navigation phụ (chi tiết, đổi nguồn, sửa thông tin, tải/xuất).
/// Chế độ sheet theo trạng thái truyện — `.shelf` khi truyện còn trên kệ, `.history` khi chỉ còn
/// trong lịch sử — nên các mục hiện ra khớp với chỗ truyện đang thực sự nằm.
struct ShelfSearchView: View {
    private let historyHeaderHeight: CGFloat = 40
    private let historyRowHeight: CGFloat = 45
    private let historySectionSpacing: CGFloat = 12
    private let maxVisibleHistoryRows = 4

    @Environment(\.modelContext) var modelContext

    @Query(sort: \Book.lastReadDate, order: .reverse) private var allBooks: [Book]
    /// `catalog` (gồm cả nguồn chưa cài) như `@Query` cũ; `ShelfSearchView+Actions.swift` dùng tới.
    var allExtensions: [Extension] { ExtensionLibraryRepository.shared.catalog }
    @AppStorage(SearchHistoryStore.storageKey) private var searchHistoryJSON = "[]"
    @ObservedObject private var newChapters = NewChapterInboxManager.shared

    @State private var searchQuery = ""
    @State private var readerRoute: ShelfReaderRoute? = nil
    @State private var actionTarget: BookSheetAction.Target? = nil
    /// `internal` (không `private`): khối hành động nằm ở `ShelfSearchView+Actions` — file khác, mà
    /// `private` của Swift là phạm vi **file**.
    @State var detailTargetBook: Book? = nil
    @State var navigateToBookDetail = false
    @State var editingInfoBook: Book? = nil
    /// Lên kệ xong mời chọn bộ sưu tập, như màn Chi tiết / Reader — `ShelfSearchView+Actions`.
    @State var collectionPickerBook: Book? = nil
    /// "Mở trong trình duyệt" (`ShelfSearchView+Actions` ghi): hành động tới khi sheet nhấn giữ **còn đang đóng** ⇒ xếp
    /// hàng ở đây, mở trong `onDismiss` của sheet (`bookBrowserPresentation`).
    @State var queuedBrowserBook: Book? = nil
    @State private var browserBook: Book? = nil
    /// "Đọc tiếp" của sheet nhấn giữ — cũng chờ `onDismiss` như trình duyệt (`openReader(_:queued:)`).
    @State private var queuedReaderRoute: ShelfReaderRoute? = nil
    /// Sheet tải/xuất — sách + loại tác vụ đi chung một item (`TaskSheetRequest`, 1.3.654).
    @State var taskSheetRequest: TaskSheetRequest? = nil
    @State var downloadedChaptersBook: Book? = nil
    @State var changeSourceTargetBook: Book? = nil
    @State var navigateToChangeSource = false
    @State var isProcessingDeletion = false

    var activeExtensions: [Extension] {
        ExtensionLibraryRepository.shared.installed
    }

    /// Bản đã decode của `searchHistoryJSON`, **chỉ** cho đường hiển thị (`matchingHistory`). `body` đọc
    /// `matchingHistory` 3 lần mỗi phím gõ — decode JSON ở mỗi lần đọc là việc thừa.
    @State private var displayedHistory: [String] = []

    /// Đường **ghi** đọc thẳng JSON, không qua cache: cache chỉ được nạp khi `onChange(initial:)` chạy, nếu
    /// một lần ghi đến trước đó mà đọc cache rỗng thì `addQuery`/`filter` sẽ ghi đè mất cả lịch sử.
    private var searchHistory: [String] {
        get { SearchHistoryStore.decode(searchHistoryJSON) }
        nonmutating set {
            displayedHistory = newValue
            searchHistoryJSON = SearchHistoryStore.encode(newValue)
        }
    }

    // Lịch sử hiển thị: lọc theo từ đang nhập khi có query, ngược lại hiện toàn bộ.
    private var matchingHistory: [String] {
        guard !trimmedQuery.isEmpty else { return displayedHistory }
        return displayedHistory.filter { $0.localizedCaseInsensitiveContains(trimmedQuery) }
    }

    private var trimmedQuery: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var matchingHistoryHeight: CGFloat {
        guard !matchingHistory.isEmpty else { return 0 }
        let visibleRowCount = min(matchingHistory.count, maxVisibleHistoryRows)
        return historyHeaderHeight
            + historySectionSpacing
            + CGFloat(visibleRowCount) * historyRowHeight
    }

    /// Công tắc NSFW toàn app — tắt ⇒ mọi sách (kệ lẫn lịch sử) của nguồn NSFW và sách tự đánh dấu NSFW không tìm thấy.
    @AppStorage(RepositoryFilterPolicy.includeNsfwDefaultsKey) private var includeNsfw = false

    private var searchableBooks: [Book] {
        RepositoryFilterPolicy.excludingNsfwBooks(
            allBooks.filter { $0.isOnShelf || $0.isHistory },
            includeNsfw: includeNsfw,
            bookId: \.bookId,
            packageId: \.extensionPackageId
        )
    }

    private var filteredBooks: [Book] {
        guard !trimmedQuery.isEmpty else { return [] }
        // Một bản chụp cấu hình mỗi lượt lọc: khớp cả tên / tác giả đã chuyển phồn → giản của truyện bật chuyển.
        let config = TranslationConfigStore.shared.snapshot()
        return searchableBooks.filter { ShelfBookSearchMatcher.matches(query: trimmedQuery, book: $0, config: config) }
    }

    var body: some View {
        searchPresentationView
            // `initial: true` nạp cache lúc xuất hiện; về sau bắt cả lần ghi từ `SearchView` (dùng chung key).
            .onChange(of: searchHistoryJSON, initial: true) { _, json in
                displayedHistory = SearchHistoryStore.decode(json)
            }
            .glassPremeasuredSheet(item: $actionTarget, key: "Tuỳ chọn truyện", onDismiss: {
                if let book = queuedBrowserBook {
                    queuedBrowserBook = nil
                    browserBook = book
                }
                if let route = queuedReaderRoute {
                    queuedReaderRoute = nil
                    readerRoute = route
                }
            }) { target in
                BookActionSheet(
                    target: target,
                    isCheckingNewChapters: newChapters.isChecking,
                    onAction: { action in
                        handle(action, for: target.book)
                    }
                )
                .modelContext(modelContext)
            }
            .downloadedChaptersSheet(book: $downloadedChaptersBook)
            .sheet(item: $taskSheetRequest) { request in
                Group {
                    TaskOptionsSheet(book: request.book, taskType: request.taskType)
                }
                .appGlassSheet()
            }
            .bookBrowserPresentation($browserBook)
            .glassPremeasuredSheet(item: $editingInfoBook, key: "Sửa thông tin truyện") { book in
                BookInfoEditView(
                    bookId: book.bookId,
                    title: book.title,
                    author: book.author,
                    coverUrl: book.coverUrl
                )
                .modelContext(modelContext)
            }
            .glassPremeasuredSheet(item: $collectionPickerBook, key: "Chọn bộ sưu tập") { book in
                CollectionPickerSheet(bookId: book.bookId)
                    .modelContext(modelContext)
            }
            .navigationDestination(isPresented: $navigateToBookDetail) {
                bookDetailDestinationView
            }
            .navigationDestination(isPresented: $navigateToChangeSource) {
                changeSourceDestinationView
            }
    }

    /// Tách khỏi `body` để mỗi thuộc tính là một đơn vị suy luận kiểu riêng — cùng lý do
    /// `ReaderView` phải xếp tầng ở 1.3.335.
    private var searchPresentationView: some View {
        ZStack {
            VStack(spacing: 0) {
                searchBarView
                Divider()
                if trimmedQuery.isEmpty {
                    historyView
                } else {
                    if !matchingHistory.isEmpty {
                        historyView
                            .frame(height: matchingHistoryHeight)
                    }
                    resultsView
                }
            }

            if isProcessingDeletion {
                deletionOverlay
            }
        }
        .backPageTitle("Tìm trong Kệ sách & Lịch sử")
        .fullScreenCover(item: $readerRoute) { route in
            NavigationStack {
                BookContentDestination(
                    bookId: route.bookId,
                    extensionPackageId: route.extensionPackageId,
                    chapterIndex: route.chapterIndex,
                    onlineChapters: [],
                    bookTitle: nil,
                    bookAuthor: nil,
                    bookCoverUrl: nil,
                    bookDesc: nil,
                    bookDetailUrl: route.detailUrl,
                    bookSourceName: route.sourceName,
                    initialParagraphIndex: route.paragraphIndex
                )
            }
        }
    }

    @ViewBuilder
    private var searchBarView: some View {
        BookSearchBarView(text: $searchQuery) {
            searchHistory = SearchHistoryStore.addQuery(searchQuery, to: searchHistory)
        }
    }

    @ViewBuilder
    private var historyView: some View {
        if !matchingHistory.isEmpty {
            VStack(alignment: .leading, spacing: historySectionSpacing) {
                HStack {
                    Text("Lịch sử tìm kiếm")
                        .font(.headline)
                        .foregroundColor(.primary)
                    Spacer()
                    Button(action: {
                        searchHistory = []
                    }) {
                        Text("Xóa tất cả")
                            .font(.subheadline)
                            .foregroundColor(.red)
                    }
                }
                .padding(.horizontal)
                .frame(height: historyHeaderHeight)

                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(matchingHistory, id: \.self) { item in
                            HStack(spacing: 12) {
                                Button(action: {
                                    searchQuery = item
                                }) {
                                    HStack(spacing: 12) {
                                        Image(systemName: "clock")
                                            .foregroundColor(.secondary)
                                        Text(item)
                                            .foregroundColor(.primary)
                                            .lineLimit(1)
                                        Spacer()
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                Button(action: {
                                    searchHistory = searchHistory.filter { $0 != item }
                                }) {
                                    Image(systemName: "xmark")
                                        .foregroundColor(.secondary)
                                        .padding(8)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal)
                            .frame(height: historyRowHeight - 1)

                            Divider()
                                .padding(.leading, 44)
                        }
                    }
                }
                .scrollDisabled(matchingHistory.count <= maxVisibleHistoryRows)
            }
            .padding(.top, trimmedQuery.isEmpty ? 16 : 0)
        } else if trimmedQuery.isEmpty {
            VStack(spacing: 12) {
                Spacer()
                Image(systemName: "magnifyingglass")
                    .font(.largeTitle)
                    .foregroundColor(.secondary)
                Text("Nhập từ khóa để tìm truyện trong kệ sách và lịch sử")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                Spacer()
            }
            .frame(maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var resultsView: some View {
        if filteredBooks.isEmpty {
            VStack(spacing: 12) {
                Spacer()
                Image(systemName: "magnifyingglass")
                    .font(.largeTitle)
                    .foregroundColor(.secondary)
                Text("Không tìm thấy truyện nào")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Spacer()
            }
            .frame(maxHeight: .infinity)
        } else if BookListLayoutPreferences.shared.layout(for: .all).mode.isGrid {
            // Kiểu lưới theo scope "Tất cả" (không chip, không nút đổi kiểu ở màn này) dùng thẻ lưới của kệ; kiểu
            // danh sách giữ nguyên `resultRow` bên dưới (hàng `BookListItemView` trơn, không ghim/badge chương mới).
            ShelfBooksLayoutView(
                groups: [ShelfBooksLayoutView.BookGroup(id: "results", books: filteredBooks)],
                extensions: allExtensions,
                scope: .all,
                onTap: { book in
                    openReader(book)
                },
                onLongPress: { book in
                    showActions(for: book)
                }
            )
        } else {
            List {
                ForEach(filteredBooks) { book in
                    resultRow(book)
                }
            }
            .listStyle(.plain)
        }
    }

    /// Dùng `onTapGesture` + `onLongPressGesture` chứ **không** bọc `Button`: bọc Button thì nhả tay
    /// sau khi giữ vẫn kích hoạt action, mở luôn cả Reader — cùng bẫy đã ghi ở `ShelfView`.
    private func resultRow(_ book: Book) -> some View {
        let ext = allExtensions.first(where: { $0.packageId == book.extensionPackageId })
        // Cùng scope "Tất cả" với nhánh lưới ở trên; gọi trong lượt vẽ nên đổi cỡ dòng là vẽ lại.
        let rowSize = BookListLayoutPreferences.shared.layout(for: .all).rowSize
        return BookListItemView(
            item: book,
            rowSize: rowSize,
            extensionLocalPath: ext?.localPath ?? "",
            extensionIconUrl: ext?.iconUrl
        )
        .bookListPanelRow(rowSize)
        .contentShape(Rectangle())
        .onTapGesture {
            openReader(book)
        }
        .onLongPressGesture(minimumDuration: BookSheetAction.longPressMinimumDuration) {
            showActions(for: book)
        }
    }

    /// Chạm truyện, hoặc "Đọc tiếp" của sheet (`queued`: sheet còn đang đóng ⇒ mở trong `onDismiss`).
    /// Ẩn bàn phím của ô tìm **trước** khi mở (mọi loại: reader, truyện tranh, phim, âm thanh) — chạm hàng trước đây chỉ
    /// đặt `readerRoute`, bàn phím ở lại phủ lên màn vừa mở; bộ tắt khi chạm ngoài (`KeyboardDismissGesture`) không đủ: nó
    /// không có khi chọn "Không tắt bàn phím", và rời màn thì phải luôn tắt.
    func openReader(_ book: Book, queued: Bool = false) {
        hideKeyboard()
        newChapters.markSeen(bookId: book.bookId)
        let route = ShelfReaderRoute(resuming: book)
        if queued {
            queuedReaderRoute = route
        } else {
            readerRoute = route
        }
    }

    /// Nhấn giữ ⇒ sheet hành động; ẩn bàn phím trước để mọi lối đi tiếp (Đọc tiếp, Chi tiết, Đổi nguồn, trình duyệt…) không
    /// mang bàn phím theo.
    private func showActions(for book: Book) {
        hideKeyboard()
        BookSheetAction.playLongPressFeedback()
        actionTarget = BookSheetAction.Target(
            book: book,
            mode: book.isOnShelf ? .shelf : .history
        )
    }
}
