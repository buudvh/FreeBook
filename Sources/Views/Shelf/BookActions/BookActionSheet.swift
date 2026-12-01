import SwiftUI
import SwiftData

/// Sheet tuỳ chọn một cuốn sách: mở bằng nút **⋮** ở Kệ sách / Lịch sử (ở đó nhấn giữ là vào chế độ chọn nhiều —
/// `ShelfView+Selection`), bằng **nhấn giữ** trong một bộ sưu tập và ở Tìm trên kệ.
///
/// Thay cho `.contextMenu` cũ: menu ngữ cảnh của SwiftUI chỉ nhận được `Button`/`Link`, không dựng
/// được phần đầu có ảnh bìa lẫn danh sách bộ sưu tập bấm thêm/bớt tại chỗ.
///
/// Từ 1.3.334 hai mục "Xem chi tiết" và "Ghim" **không còn là hàng riêng**: phần đầu (bìa + tên) chạm
/// để xem chi tiết, nhấn giữ để ghim/bỏ ghim. Điều kiện hiện hai hành động đó giữ y như khi chúng còn
/// là hàng — chi tiết chỉ có với truyện không phải TXT nội bộ (hoặc ở Lịch sử), ghim không có ở Lịch sử.
///
/// Từ 1.3.337 hai hàng kệ sách cũng rời danh sách: `shelfToggleButton` ở **góc dưới phải** phần đầu làm
/// cả hai chiều, chọn theo `book.isOnShelf`. Sheet **không** còn `NavigationStack`, tiêu đề "Tuỳ chọn
/// truyện" và nút "Xong" — chỉ còn tay cầm vuốt xuống.
///
/// Dải "Đọc tiếp" (`BookContinueReadingStrip`) là section riêng ngay dưới phần đầu.
///
/// Sheet **tự** lo phần bộ sưu tập (qua `BookCollectionCoordinator`), còn các hành động khác chỉ phát
/// `BookSheetAction` cho màn gọi nó xử lý — vì chúng cần navigation/sheet của riêng màn đó.
struct BookActionSheet: View {
    let target: BookSheetAction.Target
    var isCheckingNewChapters: Bool = false
    let onAction: (BookSheetAction) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: [SortDescriptor(\BookCollection.sortOrder), SortDescriptor(\BookCollection.createdAt)])
    private var allCollections: [BookCollection]

    @State private var showingCreateAlert = false
    @State private var newCollectionName = ""

    private var book: Book { target.book }
    /// "truyện" / "video" / "audio" (1.3.1056) — chữ của sheet theo loại, suy như lối mở nội dung.
    private var itemNoun: String { BookContentKindResolver.kind(bookId: book.bookId, packageId: book.extensionPackageId).shelfItemNoun }

    /// `nil` khi sheet không mở từ trong một bộ sưu tập. Bóc ra thành computed property để phần thân
    /// `@ViewBuilder` chỉ dùng `if let` — khớp đúng lối viết của các view khác trong repo.
    private var currentCollectionId: String? {
        if case .collection(let id) = target.mode { return id }
        return nil
    }

    private var memberCollections: [BookCollection] {
        book.collections.sorted { lhs, rhs in
            lhs.sortOrder == rhs.sortOrder ? lhs.createdAt < rhs.createdAt : lhs.sortOrder < rhs.sortOrder
        }
    }

    private var availableCollections: [BookCollection] {
        let memberIds = Set(book.collections.map { $0.collectionId })
        return allCollections.filter { !memberIds.contains($0.collectionId) }
    }

    var body: some View {
        List { Group {
            Section {
                header
            } header: {
                SectionHelpHeader(itemNoun.capitalized, texts: [Text(headerHint)])
            }

            Section {
                BookContinueReadingStrip(book: book) { emit(.continueReading) }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                collectionRows
            } header: {
                SectionHelpHeader("Bộ sưu tập", paragraphs: ["Bỏ khỏi bộ sưu tập không xoá \(itemNoun) khỏi kệ sách."])
            }

            Section {
                actionPanel
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            } header: {
                Text("Thao tác")
            }
        }.glassSheetRows() }
        .listStyle(.insetGrouped)
        .task(id: book.bookId) {
            // Hàng "Xoá bản tải" của phim đọc tóm tắt từ `VideoOfflineLibrary`.
            if ExtensionContentKind.resolve(packageId: book.extensionPackageId) == .video {
                VideoOfflineLibrary.shared.refresh(bookId: book.bookId)
            }
        }
        // Cao đúng nội dung (1.3.1181, anh Bửu: nấc 85% cố định "che mất một phần nội dung, làm tự điều chỉnh chiều cao theo
        // các sheet của lọc name") — dài hơn màn thì hệ thống kẹp ở nấc cao nhất; lần đầu trong phiên mở ở nấc cũ rồi khớp.
        .fittedSheet("Tuỳ chọn \(itemNoun)", fallbackDetent: .fraction(0.85))
        // Không còn nút "Xong" nên phải để lộ tay cầm: vuốt xuống là đường đóng duy nhất.
        .presentationDragIndicator(.visible)
        .alert("Bộ sưu tập mới", isPresented: $showingCreateAlert) {
            TextField("Tên bộ sưu tập", text: $newCollectionName)
                .textInputAutocapitalization(.sentences)
            Button("Tạo") { createCollectionAndAdd() }
            Button("Hủy", role: .cancel) { newCollectionName = "" }
        } message: {
            Text("\(itemNoun.capitalized) sẽ được thêm vào bộ sưu tập vừa tạo.")
        }
    }

    // MARK: - Phần đầu

    /// Chi tiết chỉ mở được khi truyện có nguồn để mở: đúng điều kiện của hàng "Xem chi tiết" cũ.
    /// Phim / âm thanh thì không (1.3.737): bấm đã mở thẳng màn xem / màn nghe, trang Chi tiết không có lối vào từ đây.
    private var canOpenDetail: Bool {
        guard !ExtensionContentKind.resolve(packageId: book.extensionPackageId).isPlayable else { return false }
        return target.mode == .history || !book.isLocalBook
    }

    private var canTogglePin: Bool {
        target.mode != .history
    }

    private var headerHint: String {
        let shelf = "Nút góc dưới phải: \(book.isOnShelf ? "xoá khỏi kệ sách" : "thêm vào kệ sách")."
        switch (canOpenDetail, canTogglePin) {
        case (true, true):
            return "Chạm phần trên để xem chi tiết, nhấn giữ để \(book.isPinned ? "bỏ ghim" : "ghim lên đầu kệ"). \(shelf)"
        case (true, false):
            return "Chạm phần trên để xem chi tiết. \(shelf)"
        case (false, true):
            return "Nhấn giữ phần trên để \(book.isPinned ? "bỏ ghim" : "ghim lên đầu kệ"). \(shelf)"
        case (false, false):
            return shelf
        }
    }

    /// Phần đầu gồm **hai lớp không lồng nhau** trong một `ZStack`: khối bìa + tên nhận cử chỉ chạm/nhấn giữ, và
    /// hàng hai nút (Sửa thông tin, Kệ) nằm **trên** ở góc dưới phải. Nút là *sibling* của vùng có cử chỉ chứ không
    /// phải con của nó (gắn `overlay` lên vùng có cử chỉ là để hai bên tranh nhau cùng một cú chạm).
    ///
    /// Từ 1.3.607: bìa 86×120, trạng thái ghim là `CoverPinBadge` ở góc trên trái bìa (thay dòng "Đang ghim đầu
    /// kệ"), bỏ icon ⓘ trang trí. Từ 1.3.610: hàng nút xuống đáy thay cho cột bên phải — cột đó cao bằng bìa nên
    /// chiếm cả dải phải, tên truyện bị ép xuống dòng sớm; nay tên/tác giả chiếm hết bề ngang, cột chữ chừa sẵn
    /// `actionRowHeight` ở đáy để chữ không chạm nút.
    @ViewBuilder
    private var header: some View {
        ZStack(alignment: .bottomTrailing) {
            headerTappableContent
            HStack(spacing: 8) {
                editInfoButton
                shelfToggleButton
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var headerTappableContent: some View {
        HStack(alignment: .top, spacing: 12) {
            BookCoverView(bookId: book.bookId, coverUrl: book.coverUrl, width: Self.coverWidth, height: Self.coverHeight, host: book.host, extensionPackageId: book.extensionPackageId)
                .cornerRadius(6)
                // Ghim nhô nhẹ ra ngoài góc trên trái bìa — vẫn nằm trong lề của ô `List`.
                .overlay(alignment: .topLeading) {
                    if book.isPinned {
                        CoverPinBadge(diameter: 24)
                            .offset(x: -6, y: -6)
                    }
                }

            VStack(alignment: .leading, spacing: 6) {
                Text(DisplayTextFormatter.titleCase(displayedTitle))
                    .font(.headline)
                    .lineLimit(3)

                if !book.author.isEmpty {
                    Text(DisplayTextFormatter.titleCase(displayedAuthor))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }

                // Chừa chỗ cho hàng nút ở góc dưới phải (lớp trên trong `header`): cột cao ít nhất bằng bìa,
                // tên dài hơn bìa thì cả phần đầu cao thêm và nút vẫn nằm đáy.
                Spacer(minLength: 0)
                Color.clear.frame(height: Self.actionRowHeight)
            }
            .frame(maxWidth: .infinity, minHeight: Self.coverHeight, alignment: .topLeading)
        }
        .contentShape(Rectangle())
        // `onTapGesture` phải đăng ký **trước** `onLongPressGesture`, ngược lại chạm nhanh cũng bị
        // nhận diện là nhấn giữ và không bao giờ mở được chi tiết.
        .onTapGesture {
            guard canOpenDetail else { return }
            emit(.openDetail)
        }
        .onLongPressGesture(minimumDuration: BookSheetAction.longPressMinimumDuration) {
            guard canTogglePin else { return }
            BookSheetAction.playLongPressFeedback()
            emit(.togglePin)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(DisplayTextFormatter.titleCase(displayedTitle))
        .accessibilityValue(book.isPinned ? "Đang ghim đầu kệ" : "")
        .accessibilityHint(headerHint)
        .accessibilityAddTraits(canOpenDetail ? .isButton : [])
    }

    private static let coverWidth: CGFloat = 86
    private static let coverHeight: CGFloat = 120
    /// Chiều cao hàng nút (khung 32 của `editInfoButton` / `shelfToggleButton`).
    private static let actionRowHeight: CGFloat = 32

    /// Nút icon sửa thông tin đặt cạnh nút thêm kệ ở góc dưới phải.
    @ViewBuilder
    private var editInfoButton: some View {
        Button {
            emit(.editInfo)
        } label: {
            Image(systemName: "square.and.pencil")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Sửa thông tin")
    }

    /// Nút icon thêm/xóa kệ sách ở góc dưới phải phần đầu.
    @ViewBuilder
    private var shelfToggleButton: some View {
        Button {
            emit(book.isOnShelf ? .removeFromShelfOnly : .addToShelf)
        } label: {
            Image(systemName: book.isOnShelf ? "bookmark.slash.fill" : "bookmark.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(book.isOnShelf ? .red : .white)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(book.isOnShelf ? "Xoá khỏi kệ sách" : "Thêm vào kệ sách")
    }

    /// Ba cấp của popup dịch + phồn → giản của truyện (`BookDisplayTranslation`).
    private var displayedTitle: String {
        BookDisplayTranslation.text(book.title, BookDisplayTranslation.options(for: book))
    }

    private var displayedAuthor: String {
        BookDisplayTranslation.author(book.author, BookDisplayTranslation.options(for: book))
    }

    // MARK: - Bộ sưu tập

    @ViewBuilder
    private var collectionRows: some View {
        if memberCollections.isEmpty {
            Text("Chưa thuộc bộ sưu tập nào")
                .font(.subheadline)
                .foregroundColor(.secondary)
        } else {
            ForEach(memberCollections) { collection in
                HStack {
                    Image(systemName: "folder")
                        .foregroundColor(.white)
                    Text(collection.name)
                        .lineLimit(1)
                    Spacer()
                    Button {
                        BookActionRunner.removeFromCollection(book, collectionId: collection.collectionId, in: modelContext)
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .foregroundColor(.red)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Bỏ khỏi \(collection.name)")
                }
            }
        }

        // Dấu "+" **cuối danh sách** theo yêu cầu: chọn bộ có sẵn hoặc tạo bộ mới ngay tại đây.
        Menu {
            ForEach(availableCollections) { collection in
                Button {
                    addToCollection(collection.collectionId)
                } label: {
                    Label(collection.name, systemImage: "folder")
                }
            }

            if !availableCollections.isEmpty {
                Divider()
            }

            Button {
                newCollectionName = ""
                showingCreateAlert = true
            } label: {
                Label("Tạo bộ sưu tập mới…", systemImage: "folder.badge.plus")
            }
        } label: {
            Label("Thêm vào bộ sưu tập", systemImage: "plus.circle.fill")
        }
    }

    private func addToCollection(_ collectionId: String) {
        let res = BookCollectionCoordinator.shared.addBook(bookId: book.bookId, toCollection: collectionId, in: modelContext)
        if case .failure(let err) = res {
            AppLogger.shared.log("❌ [BookActionSheet] Lỗi thêm vào bộ sưu tập: \(err.localizedDescription)")
            ToastManager.shared.show(message: err.localizedDescription, type: .error)
        }
    }

    private func createCollectionAndAdd() {
        let res = BookCollectionCoordinator.shared.createCollection(name: newCollectionName, in: modelContext)
        newCollectionName = ""
        switch res {
        case .success(let collection):
            addToCollection(collection.collectionId)
        case .failure(let err):
            ToastManager.shared.show(message: err.localizedDescription, type: .error)
        }
    }

    // MARK: - Hành động

    /// Phần thao tác (1.3.1014, anh Bửu duyệt mockup — "sửa các option phía dưới bộ sưu tập thành dạng lưới"): dải
    /// "Chuyển sang nguồn …" (truyện mất nguồn) + dải "Đổi nguồn" (`BookActionStrip`), rồi lưới 4 cột (`BookActionTileGrid`,
    /// hàng cuối không đủ 4 ô thì căn giữa) — ô xoá đỏ luôn đứng cuối. Thêm / bỏ kệ sách vẫn là nút ở phần đầu
    /// (`shelfToggleButton`). Loại nội dung suy lúc chạy: truyện tranh xuất CBZ/PDF, phim xuất tập đã tải; truyện / phim
    /// nhập từ file (`LocalMediaPackage`) không tải offline; âm thanh chưa có tải / xuất.
    @ViewBuilder
    private var actionPanel: some View {
        let kind = ExtensionContentKind.resolve(packageId: book.extensionPackageId)
        let isLocalMedia = LocalMediaPackage.isLocalMedia(packageId: book.extensionPackageId)
        VStack(spacing: 8) {
            if !book.isLocalBook {
                MissingSourceRebindActionRows(book: book) { dismiss() }
                BookActionStrip(title: "Đổi nguồn", systemImage: "arrow.triangle.2.circlepath") { emit(.changeSource) }
            }
            BookActionTileGrid {
                if !book.isLocalBook {
                    tile(.openInBrowser, "Mở trình duyệt", "safari")
                }
                if !isLocalMedia, kind != .audio {
                    tile(.download, kind == .video ? "Tải video offline" : (kind == .comic ? "Tải ảnh offline" : "Tải truyện"), "arrow.down.circle")
                }
                if kind != .audio {
                    tile(.exportEbook, kind == .video ? "Xuất video đã tải" : (kind == .comic ? "Xuất chương đã tải" : "Xuất ebook"), "square.and.arrow.up")
                }
                tile(.retranslateChapterTitles, "Dịch lại tên chương", "arrow.clockwise.circle")
                // Album / phim ⇒ thêm mọi bài / tập vào playlist (ô tự tải mục lục + mở sheet chọn playlist).
                if let playlistKind = PlaylistKind(contentKind: BookContentKindResolver.kind(bookId: book.bookId, packageId: book.extensionPackageId)) {
                    PlaylistAddBookActionRow(book: book, kind: playlistKind)
                }
                if currentCollectionId != nil {
                    tile(.removeFromCurrentCollection, "Bỏ khỏi bộ sưu tập này", "folder.badge.minus")
                        .accessibilityHint("\(itemNoun.capitalized) vẫn ở trên kệ sách")
                }
                // Nguồn NSFW đã ẩn theo nguồn ⇒ không cần dấu riêng. Đọc dấu trong `body` ⇒ nhãn đổi ngay khi dấu đổi.
                if !RepositoryFilterPolicy.isNsfwSource(packageId: book.extensionPackageId) {
                    let marked = NsfwBookMarkStore.shared.isMarked(book.bookId)
                    tile(.toggleNsfwMark, marked ? "Bỏ đánh dấu NSFW" : "Đánh dấu NSFW", marked ? "eye" : "eye.slash")
                }
                // Ô đỏ đứng cuối. Kiểm "còn file tải" ở đây (không để ô tự ẩn) để lưới không giữ chỗ cho ô rỗng.
                if kind == .video, !isLocalMedia, VideoOfflineLibrary.shared.summary(bookId: book.bookId).hasFiles {
                    VideoDownloadsActionRow(bookId: book.bookId)
                }
                if target.mode == .history {
                    tile(.removeFromHistory, "Xoá lịch sử", "clock.badge.xmark", destructive: true)
                } else {
                    tile(.deleteBook, "Xoá", "trash.fill", destructive: true)
                }
            }
        }
    }

    private func tile(_ action: BookSheetAction, _ title: String, _ icon: String, destructive: Bool = false) -> BookActionTile {
        BookActionTile(title: title, systemImage: icon, isDestructive: destructive) {
            emit(action)
        }
    }

    /// Đóng sheet **trước**, phát hành động ở turn sau. Nhiều hành động mở tiếp một sheet khác
    /// (`TaskOptionsSheet`, `BookInfoEditView`) hoặc một navigation; phát ngay trong lúc sheet này còn
    /// đang đóng làm hai lớp trình bày chọi nhau và lớp mới không hiện — cùng lý do với
    /// `NotificationInboxView(onOpenBook:)` ở `ShelfView`.
    private func emit(_ action: BookSheetAction) {
        if action == .togglePin {
            onAction(action)
            return
        }
        dismiss()
        let handler = onAction
        DispatchQueue.main.async {
            handler(action)
        }
    }
}
