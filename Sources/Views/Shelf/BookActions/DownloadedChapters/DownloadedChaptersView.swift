import SwiftUI

/// Màn **"Chương đã tải"** (1.3.1364, anh Bửu duyệt mockup: "Duyệt, làm cả truyện tranh"): chỉ liệt kê chương đã có bản
/// trên máy của một truyện chữ / truyện tranh — xoá một chương (🗑 hoặc vuốt trái, không hỏi), chọn nhiều rồi xoá, hoặc xoá
/// tất cả (hai cách sau hỏi lại). Chương xoá vẫn ở mục lục, mở lại là tải lại từ nguồn; dung lượng trả lại thật
/// (`DownloadedChapterCoordinator`).
///
/// Hai lối vào: ô "Chương đã tải" của sheet nhấn giữ (`BookActionSheet` ⇒ `.manageDownloadedChapters` ⇒
/// `.downloadedChaptersSheet(book:)` của màn gọi) và nút 📁 ở đầu mục lục Reader (`ReaderChapterListView`, màu theo nền đọc).
///
/// - Chế độ chọn: "Chọn" ⇒ ô tròn đầu hàng, "Chọn hết" / "Xong"; **nhấn giữ** một hàng ⇒ chọn cả đoạn từ hàng chọn gần nhất
///   tới hàng đó (ngoài chế độ chọn: vào chế độ chọn với hàng đó).
/// - Nút đỏ ở đáy: chưa chọn gì ⇒ "Xoá tất cả N chương"; có chọn ⇒ "Xoá N chương · dung lượng".
/// - Truyện đang có tác vụ tải / xuất ⇒ từ chối, toast.
struct DownloadedChaptersView: View {
    let book: Book
    var palette: ChapterTOCPalette = .system
    /// Nền đặc (mở từ Reader theo nền đọc); `nil` ⇒ nền kính của nơi trình bày.
    var background: Color? = nil

    @State var listing: DownloadedChapterListing? = nil
    @State var searchText = ""
    @State var isSelecting = false
    @State var selected: Set<Int> = []
    /// Hàng chọn / bỏ chọn gần nhất — mốc cho nhấn giữ chọn cả đoạn.
    @State var anchorIndex: Int? = nil
    @State var isDeleting = false
    @State var isConfirmingDelete = false

    var bookId: String { book.bookId }

    var isComic: Bool {
        BookContentKindResolver.kind(bookId: book.bookId, packageId: book.extensionPackageId) == .comic
    }

    var items: [DownloadedChapterListing.Item] { listing?.items ?? [] }

    /// Hàng đang hiện theo ô tìm.
    var visibleItems: [DownloadedChapterListing.Item] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return items }
        return items.filter { $0.title.localizedStandardContains(query) || "\($0.index + 1)" == query }
    }

    var body: some View {
        VStack(spacing: 0) {
            titleRow
            bookRow
            ChapterTOCSearchField(
                text: $searchText,
                placeholder: items.isEmpty ? "Tìm chương" : "Tìm trong \(items.count) chương",
                palette: palette
            )
            .padding(.trailing, -6)
            .padding(.horizontal, HeaderMetrics.horizontalMargin)
            .padding(.bottom, 8)
            content
            deleteBar
        }
        .background { (background ?? .clear).ignoresSafeArea() }
        .task { await reload() }
        .confirmationDialog(confirmTitle, isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button(confirmButtonTitle, role: .destructive) { deleteConfirmed() }
            Button("Huỷ", role: .cancel) {}
        } message: {
            Text("Chương vẫn ở mục lục; mở lại sẽ tải lại từ nguồn.")
        }
    }

    // MARK: - Đầu màn

    private var titleRow: some View {
        HStack(spacing: 8) {
            Text(isSelecting ? "Đã chọn \(selected.count)" : "Chương đã tải")
                .font(.system(size: HeaderMetrics.rowTitleFontSize, weight: .bold))
                .foregroundColor(palette.title)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if isSelecting {
                Button(allVisibleSelected ? "Bỏ chọn hết" : "Chọn hết", action: toggleSelectAll)
                    .headerTextButton()
                Button("Xong") { exitSelection() }
                    .headerTextButton()
            } else {
                Button("Chọn") { isSelecting = true }
                    .headerTextButton()
                    .disabled(items.isEmpty || isDeleting)
            }
        }
        .frame(minHeight: HeaderMetrics.rowHeight)
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 20)
    }

    private var bookRow: some View {
        HStack(alignment: .center, spacing: 12) {
            BookCoverView(
                bookId: book.bookId,
                coverUrl: book.coverUrl,
                width: 46,
                height: 64,
                host: book.host,
                extensionPackageId: book.extensionPackageId
            )
            .clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 4) {
                Text(displayTitle)
                    .font(.headline)
                    .foregroundColor(palette.text)
                    .lineLimit(2)
                Text(summaryText)
                    .font(.subheadline)
                    .foregroundColor(palette.secondaryText)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.vertical, 10)
    }

    private var displayTitle: String {
        BookDisplayTranslation.title(
            book.title,
            ChineseTextPipeline.options(bookId: book.bookId, packageId: book.extensionPackageId)
        )
    }

    /// "320 / 445 chương · 8,4 MB" — chưa đếm xong thì giữ chỗ cùng một dòng.
    private var summaryText: String {
        guard let listing else { return "Đang đếm chương đã tải…" }
        let size = DownloadedChapterListing.formattedSize(listing.totalBytes)
        return "\(listing.items.count) / \(listing.chapterCount) chương · \(size)"
    }

    // MARK: - Danh sách

    @ViewBuilder
    private var content: some View {
        if listing == nil {
            stateText(nil, showsProgress: true)
        } else if items.isEmpty {
            stateText("Chưa có chương nào đã tải", showsProgress: false)
        } else if visibleItems.isEmpty {
            stateText("Không có chương khớp", showsProgress: false)
        } else {
            List {
                ForEach(visibleItems) { item in
                    DownloadedChapterRow(
                        item: item,
                        palette: palette,
                        isSelecting: isSelecting,
                        isSelected: selected.contains(item.index),
                        onTap: { tap(item) },
                        onLongPress: { longPress(item) },
                        onDelete: { deleteOne(item) }
                    )
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .disabled(isDeleting)
        }
    }

    private func stateText(_ text: String?, showsProgress: Bool) -> some View {
        VStack(spacing: 10) {
            if showsProgress {
                ProgressView().tint(palette.secondaryText)
            }
            if let text {
                Text(text)
                    .font(.subheadline)
                    .foregroundColor(palette.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Nút xoá ở đáy

    private var deleteBar: some View {
        Button(action: requestBulkDelete) {
            HStack(spacing: 8) {
                if isDeleting {
                    ProgressView().tint(.white)
                }
                Text(deleteBarTitle)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(.appFilled(.red))
        .disabled(items.isEmpty || isDeleting)
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    var selectedBytes: Int64 {
        items.reduce(0) { selected.contains($1.index) ? $0 + $1.bytes : $0 }
    }

    private var deleteBarTitle: String {
        if isDeleting { return "Đang xoá…" }
        if selected.isEmpty { return "Xoá tất cả \(items.count) chương" }
        return "Xoá \(selected.count) chương · \(DownloadedChapterListing.formattedSize(selectedBytes))"
    }

    private var confirmTitle: String {
        selected.isEmpty ? "Xoá bản tải của cả \(items.count) chương?" : "Xoá bản tải của \(selected.count) chương?"
    }

    private var confirmButtonTitle: String {
        selected.isEmpty ? "Xoá tất cả" : "Xoá \(selected.count) chương"
    }
}
