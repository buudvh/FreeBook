import SwiftUI

/// Khung danh sách truyện phía kệ (tab Kệ sách, tab Lịch sử, chi tiết Bộ sưu tập, kết quả lưới của Tìm trên kệ),
/// dựng theo kiểu hiển thị của `scope` trong `BookListLayoutPreferences` (đọc trong `body` ⇒ sheet "Kiểu hiển thị"
/// ghi xong là vẽ lại ngay).
///
/// Hai nhánh tách hẳn nhau:
/// - `.list`: `List` `.plain` + `Section` + `ShelfBookRowView` dạng panel bo góc (`bookListPanelRow`, không vạch
///   ngăn), chân `LoadMoreFooter` cuối danh sách; cỡ dòng theo `BookListLayout.rowSize`.
/// - `.grid` / `.coverOnly`: `ScrollView` + `LazyVGrid` N cột với `ShelfBookGridCardView`. **`LazyVGrid` tuyệt đối
///   không lồng trong `List`** (crash `EXC_BREAKPOINT` ở 1.3.269, xem `CollectionsTabView`).
///
/// Mọi hàng/thẻ dùng `onTapGesture` + `onLongPressGesture` chứ **không** bọc `Button`: bọc Button thì nhả tay sau khi
/// giữ vẫn kích hoạt action, mở luôn cả Reader. View này chỉ phát sự kiện; rung, `markSeen`, mở Reader/sheet là
/// việc của nơi dùng (mỗi màn có luật riêng — Lịch sử không `markSeen`).
///
/// Hai tuỳ chọn opt-in (Kệ Sách / Lịch Sử dùng, Bộ sưu tập + Tìm trên kệ không truyền ⇒ y như cũ):
/// - `onMore`: nút ⋮ trên mỗi hàng / thẻ (`ShelfBookMoreButton`) — mở sheet tuỳ chọn truyện thay cho nhấn giữ.
/// - `selection`: chế độ chọn nhiều — chạm và nhấn giữ đều chọn / bỏ (`onToggle`), ⋮ ẩn, vuốt ngang tắt, mỗi hàng / thẻ
///   có vòng chọn (`ShelfBookSelectionMark`), hàng đã chọn nền nhấn mờ / bìa đã chọn viền nhấn.
@MainActor
struct ShelfBooksLayoutView: View {
    /// Trạng thái chọn nhiều của nơi dùng: tập `bookId` đã chọn + hàm chọn / bỏ một truyện.
    struct Selection {
        let selectedIds: Set<String>
        let onToggle: (Book) -> Void
    }

    /// Tiêu đề một nhóm (`ShelfSectionHeaderView`).
    struct Header {
        let title: String
        let icon: String
        let color: Color
        let count: Int
        /// Nút "Sắp xếp lại" cuối tiêu đề (nhóm "Đang ghim" của Kệ sách). `nil` ⇒ không có nút.
        var onReorder: (() -> Void)? = nil
    }

    /// Một nhóm truyện. `header == nil` ⇒ dựng thẳng các hàng, không bọc `Section` (kệ chưa ghim truyện nào, kết
    /// quả Tìm trên kệ) để không có tiêu đề nhóm lơ lửng một mình.
    struct BookGroup: Identifiable {
        let id: String
        var header: Header? = nil
        let books: [Book]
    }

    /// Hành động vuốt ngang của hàng (Bộ sưu tập: "Bỏ khỏi bộ"). Chỉ có ở kiểu danh sách — `LazyVGrid` không có
    /// `swipeActions`; kiểu lưới dựa vào sheet nhấn giữ (đã có cùng mục).
    struct SwipeAction {
        let title: String
        let systemImage: String
        let perform: (Book) -> Void
    }

    let groups: [BookGroup]
    let extensions: [Extension]
    let scope: BookListLayoutScope
    /// Chủ đề diễn đàn / bài báo vẽ bằng `ShelfForumNewsRowView` (dáng Khám phá) ở kiểu danh sách — opt-in của Kệ /
    /// Lịch sử (1.3.1311); Bộ sưu tập, Tìm trên kệ giữ hàng truyện. Kiểu lưới không đổi.
    var forumNewsRows: Bool = false
    /// Luôn kiểu danh sách dù kiểu hiển thị của `scope` là lưới (Kệ đang lọc Diễn đàn / Tin tức — như Khám phá).
    var forcesList: Bool = false
    /// Còn truyện chưa hiện (phân trang 50/lượt của nơi dùng) ⇒ có sentinel tải thêm ở cuối.
    var hasMore: Bool = false
    var onLoadMore: () -> Void = {}
    /// Hết truyện để hiện ⇒ dòng "Đã hết · …" (vd. "128 truyện"); `nil` ⇒ không có dòng (danh sách ngắn, chưa từng
    /// phân trang — nơi dùng tự quyết).
    var endCaption: String? = nil
    var swipeAction: SwipeAction? = nil
    /// Nút ⋮ (opt-in); `nil` ⇒ không có nút.
    var onMore: ((Book) -> Void)? = nil
    /// Chế độ chọn nhiều đang bật; `nil` ⇒ chạm mở (`onTap`), nhấn giữ gọi `onLongPress`.
    var selection: Selection? = nil
    let onTap: (Book) -> Void
    let onLongPress: (Book) -> Void

    var body: some View {
        let layout = BookListLayoutPreferences.shared.layout(for: scope)
        if layout.mode.isGrid && !forcesList {
            gridView(layout)
        } else {
            listView(layout.rowSize)
        }
    }

    // MARK: - Danh sách

    private func listView(_ rowSize: BookListRowSize) -> some View {
        List { Group {
            ForEach(groups) { group in
                if let header = group.header {
                    Section {
                        listRows(group.books, rowSize: rowSize)
                    } header: {
                        headerView(header)
                    }
                    .listSectionSeparator(.hidden)
                } else {
                    listRows(group.books, rowSize: rowSize)
                }
            }

            // Hàng chân id cố định (1.3.819): đổi id mỗi lượt nạp làm `List` nạp lại cả bảng (trắng xoá, lệch vị trí).
            // Vòng xoay mới + kích hoạt lại do `LoadMoreFooter` lo theo `token` (số truyện đã hiện).
            if let phase = footerPhase {
                footer(phase, token: groups.reduce(0) { $0 + $1.books.count })
                    .bookListPanelRowChrome()
                    .id("loadMoreFooter")
            }
        }.glassSheetRows() }
        .listStyle(.plain)
    }

    private func listRows(_ books: [Book], rowSize: BookListRowSize) -> some View {
        ForEach(books) { book in
            listRow(book, rowSize: rowSize)
        }
    }

    @ViewBuilder
    private func listRow(_ book: Book, rowSize: BookListRowSize) -> some View {
        let isSelected = selection?.selectedIds.contains(book.bookId) == true
        let row = HStack(spacing: 8) {
            rowContent(book, rowSize: rowSize)
            Spacer(minLength: 0)
            listAccessory(book, isSelected: isSelected)
        }
        .bookListPanel(rowSize, isHighlighted: isSelected)
        .bookListPanelRowChrome()
        .contentShape(Rectangle())
        .onTapGesture {
            tap(book)
        }
        .onLongPressGesture(minimumDuration: BookSheetAction.longPressMinimumDuration) {
            longPress(book)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])

        // Chế độ chọn không vuốt ngang (Kệ / Lịch sử không có `swipeAction` nên nhánh không đổi giữa chừng).
        if let swipeAction, selection == nil {
            row.swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                    swipeAction.perform(book)
                } label: {
                    Label(swipeAction.title, systemImage: swipeAction.systemImage)
                }
            }
        } else {
            row
        }
    }

    @ViewBuilder
    private func rowContent(_ book: Book, rowSize: BookListRowSize) -> some View {
        if forumNewsRows, let kind = ShelfForumNewsRowView.kind(of: book) {
            ShelfForumNewsRowView(book: book, kind: kind)
        } else {
            ShelfBookRowView(book: book, extensions: extensions, rowSize: rowSize)
        }
    }

    // MARK: - Lưới

    private func gridView(_ layout: BookListLayout) -> some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 10, alignment: .top),
            count: layout.columns
        )
        let loadedCount = groups.reduce(0) { $0 + $1.books.count }

        // Tiêu đề nhóm (Đang ghim / Truyện khác / từng ngày) **dính đầu khi cuộn** như `List` `.plain` ở kiểu danh sách:
        // `pinnedViews: [.sectionHeaders]`. Lưới nằm **thẳng** trong `ScrollView` — bọc thêm một `LazyVStack` thì tiêu
        // đề không dính được.
        return ScrollView {
            LazyVGrid(
                columns: columns,
                alignment: .leading,
                spacing: layout.mode == .coverOnly ? 10 : 14,
                pinnedViews: [.sectionHeaders]
            ) {
                ForEach(groups) { group in
                    if let header = group.header {
                        Section {
                            gridCards(group.books, mode: layout.mode)
                        } header: {
                            pinnedHeader(header)
                        }
                    } else {
                        gridCards(group.books, mode: layout.mode)
                    }
                }

                // Sentinel là **footer** của một section rỗng: footer trải hết bề ngang lưới (một ô lưới chỉ chiếm một
                // cột) và được dựng lười — `onAppear` chỉ nổ khi cuộn tới cuối.
                if let phase = footerPhase {
                    Section {
                        EmptyView()
                    } footer: {
                        // Tải thêm xong mà sentinel vẫn trong màn hình (lưới bìa ngang nhiều cột rất thấp) ⇒
                        // `LoadMoreFooter` tự kích hoạt lại theo `token` (số truyện đã hiện), không kẹt tới khi người
                        // dùng cuộn; id hàng chân cố định (1.3.819).
                        footer(phase, token: loadedCount)
                            .padding(.vertical, 4)
                            .id("loadMoreFooter")
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }

    /// Tiêu đề nhóm của kiểu lưới: nền đặc để thẻ cuộn qua bên dưới không lộ ra khi tiêu đề đang dính, nền tràn qua
    /// lề 16pt hai bên để phủ hết bề ngang như tiêu đề của `List`.
    private func pinnedHeader(_ header: Header) -> some View {
        headerView(header)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemBackground).padding(.horizontal, -16))
    }

    private func gridCards(_ books: [Book], mode: BookListLayoutMode) -> some View {
        ForEach(books) { book in
            ShelfBookGridCardView(
                book: book,
                extensions: extensions,
                mode: mode,
                aspectRatio: scope.coverAspectRatio,
                accessory: cardAccessory(book)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                tap(book)
            }
            .onLongPressGesture(minimumDuration: BookSheetAction.longPressMinimumDuration) {
                longPress(book)
            }
            .accessibilityAddTraits(selection?.selectedIds.contains(book.bookId) == true ? .isSelected : [])
        }
    }

    // MARK: - ⋮ + chọn nhiều

    private func cardAccessory(_ book: Book) -> ShelfBookGridCardView.Accessory {
        if let selection {
            return .selection(isSelected: selection.selectedIds.contains(book.bookId))
        }
        if let onMore {
            return .more({ onMore(book) })
        }
        return .none
    }

    @ViewBuilder
    private func listAccessory(_ book: Book, isSelected: Bool) -> some View {
        if selection != nil {
            ShelfBookSelectionMark(isSelected: isSelected)
        } else if let onMore {
            ShelfBookMoreButton(style: .row) { onMore(book) }
        }
    }

    private func tap(_ book: Book) {
        if let selection {
            selection.onToggle(book)
        } else {
            onTap(book)
        }
    }

    private func longPress(_ book: Book) {
        if let selection {
            selection.onToggle(book)
        } else {
            onLongPress(book)
        }
    }

    // MARK: - Dùng chung

    private func headerView(_ header: Header) -> ShelfSectionHeaderView {
        ShelfSectionHeaderView(
            title: header.title,
            icon: header.icon,
            color: header.color,
            count: header.count,
            onReorder: header.onReorder
        )
    }

    /// Nạp trên máy nên không có trạng thái lỗi: còn truyện ⇒ vòng xoay, hết ⇒ "Đã hết · …" khi nơi dùng đưa chữ.
    private var footerPhase: LoadMoreFooter.Phase? {
        if hasMore { return .loading }
        return endCaption.map(LoadMoreFooter.Phase.finished)
    }

    private func footer(_ phase: LoadMoreFooter.Phase, token: Int) -> some View {
        LoadMoreFooter(phase: phase, token: token, onAppear: { scheduleLoadMore() })
    }

    /// Như bản cũ của Kệ/Lịch sử: nhích 0,3 s rồi mới tăng giới hạn, để lượt tải thêm không chen vào giữa lượt vẽ
    /// đang làm sentinel hiện ra.
    private func scheduleLoadMore() {
        let loadMore = onLoadMore
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            loadMore()
        }
    }
}
