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
///
/// **Phim = màn "Tập đã tải"** (1.3.1366, anh Bửu: "Sửa lại phần video quản lý video đã tải như chương đã tải"): cùng màn,
/// chữ đổi theo loại (`noun`), danh sách + xoá ở `DownloadedEpisodeCoordinator`. Hàng tập tải dở ghi "Tải dở", tập đang
/// tải ghi "Đang tải" và không chọn / xoá được; đang tải phim không chặn, chỉ đang xuất video mới chặn. Lối vào: ô "Tập đã
/// tải" của sheet nhấn giữ (thay ô đỏ "Xoá bản tải") và nút 📁 của sheet "Tất cả tập" ở màn xem (`VideoWatchEpisodeSheet`).
struct DownloadedChaptersView: View {
    let book: Book
    var palette: ChapterTOCPalette = .system
    /// Nền đặc (mở từ Reader theo nền đọc); `nil` ⇒ nền kính của nơi trình bày.
    var background: Color? = nil
    /// Chương đang mở của Reader (mốc "Chọn N chương trước"); `nil` ⇒ tiến độ đã lưu `Book.currentChapterIndex` — Reader
    /// lưu tiến độ có độ trễ nên mở từ mục lục Reader thì truyền chương đang hiện.
    var currentChapterIndex: Int? = nil

    @State var listing: DownloadedChapterListing? = nil
    @State var searchText = ""
    @State var isSelecting = false
    @State var selected: Set<Int> = []
    /// Hàng chọn / bỏ chọn gần nhất — mốc cho nhấn giữ chọn cả đoạn.
    @State var anchorIndex: Int? = nil
    @State var isDeleting = false
    @State var isConfirmingDelete = false

    var bookId: String { book.bookId }

    var contentKind: ExtensionContentKind {
        BookContentKindResolver.kind(bookId: book.bookId, packageId: book.extensionPackageId)
    }

    var isComic: Bool { contentKind == .comic }
    var isVideo: Bool { contentKind == .video }
    /// "chương" / "tập" (phim).
    var noun: String { isVideo ? "tập" : "chương" }

    var items: [DownloadedChapterListing.Item] { listing?.items ?? [] }
    /// Hàng chọn / xoá được (tập đang tải thì không).
    var deletableItems: [DownloadedChapterListing.Item] { items.filter(\.isDeletable) }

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
            readingRow
            ChapterTOCSearchField(
                text: $searchText,
                placeholder: items.isEmpty ? "Tìm \(noun)" : "Tìm trong \(items.count) \(noun)",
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
            Text(isVideo
                 ? "Tập vẫn ở danh sách tập; xem lại sẽ phát trực tuyến."
                 : "Chương vẫn ở mục lục; mở lại sẽ tải lại từ nguồn.")
        }
    }

    // MARK: - Đầu màn

    private var titleRow: some View {
        HStack(spacing: 8) {
            Text(isSelecting ? "Đã chọn \(selected.count)" : (isVideo ? "Tập đã tải" : "Chương đã tải"))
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
                    .disabled(deletableItems.isEmpty || isDeleting)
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

    /// "320 / 445 chương · 8,4 MB" (phim: "5 / 24 tập · 2,3 GB", chỉ đếm tập trọn vẹn; dung lượng gồm cả bản dở) — chưa
    /// đếm xong thì giữ chỗ cùng một dòng.
    private var summaryText: String {
        guard let listing else { return "Đang đếm \(noun) đã tải…" }
        let size = DownloadedChapterListing.formattedSize(listing.totalBytes)
        return "\(listing.completedCount) / \(listing.chapterCount) \(noun) · \(size)"
    }

    // MARK: - Danh sách

    @ViewBuilder
    private var content: some View {
        if listing == nil {
            stateText(nil, showsProgress: true)
        } else if items.isEmpty {
            stateText("Chưa có \(noun) nào đã tải", showsProgress: false)
        } else if visibleItems.isEmpty {
            stateText("Không có \(noun) khớp", showsProgress: false)
        } else {
            List {
                ForEach(visibleItems) { item in
                    DownloadedChapterRow(
                        item: item,
                        noun: noun,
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
        .disabled(deletableItems.isEmpty || isDeleting)
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    var selectedBytes: Int64 {
        items.reduce(0) { selected.contains($1.index) ? $0 + $1.bytes : $0 }
    }

    private var deleteBarTitle: String {
        if isDeleting { return "Đang xoá…" }
        if selected.isEmpty { return "Xoá tất cả \(deletableItems.count) \(noun)" }
        return "Xoá \(selected.count) \(noun) · \(DownloadedChapterListing.formattedSize(selectedBytes))"
    }

    private var confirmTitle: String {
        selected.isEmpty
            ? "Xoá bản tải của cả \(deletableItems.count) \(noun)?"
            : "Xoá bản tải của \(selected.count) \(noun)?"
    }

    private var confirmButtonTitle: String {
        selected.isEmpty ? "Xoá tất cả" : "Xoá \(selected.count) \(noun)"
    }
}
