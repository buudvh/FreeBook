import SwiftUI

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
/// Dải "Đọc tiếp" (`BookContinueReadingStrip`) ngay dưới phần đầu.
///
/// **Bản gọn** (1.3.1195, anh Bửu: "thiết kế lại phần context menu ở kệ sách cho gọn hơn", duyệt mockup): không còn `List`
/// chia mục (bỏ tiêu đề "Truyện" / "Bộ sưu tập" / "Thao tác" và khoảng hở giữa các mục) — một `ScrollView` + `VStack`; bìa
/// 46×64; ba nút ? · ✎ · kệ (sách + / sách ✓) vẫn ở góc dưới phải phần đầu (lời "?" gộp lời phần đầu + bộ sưu tập); bộ sưu tập là một hàng chip
/// ("📁 Tên ×", cuối hàng "+ Bộ sưu tập"); "Đổi nguồn" là ô đầu của lưới, nhãn ô rút một dòng (nhãn đủ ở trợ năng).
///
/// **Sheet đo trước** (1.3.1198, đợt 2 "hết giật sheet"): chỗ mở dùng `.glassPremeasuredSheet(item:key: "Tuỳ chọn truyện")` +
/// `.modelContext(...)` ⇒ trượt lên đúng chiều cao ngay lần đầu (bìa / số dòng tên / số ô lưới / dải "Chuyển sang nguồn" đổi
/// theo truyện). Thân là `VStack` (khung cuộn do nơi trình bày bọc), thao tác phát **sau khi sheet đóng xong**
/// (`premeasuredSheetActions.dismissThen`).
///
/// Sheet **tự** lo phần bộ sưu tập (`BookCollectionChipsRow`, qua `BookCollectionCoordinator`), còn các hành động khác chỉ phát
/// `BookSheetAction` cho màn gọi nó xử lý — vì chúng cần navigation/sheet của riêng màn đó.
struct BookActionSheet: View {
    let target: BookSheetAction.Target
    var isCheckingNewChapters: Bool = false
    let onAction: (BookSheetAction) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions

    private var book: Book { target.book }
    /// "truyện" / "video" / "audio" (1.3.1056) — chữ của sheet theo loại, suy như lối mở nội dung.
    private var itemNoun: String { BookContentKindResolver.kind(bookId: book.bookId, packageId: book.extensionPackageId).shelfItemNoun }

    /// `nil` khi sheet không mở từ trong một bộ sưu tập. Bóc ra thành computed property để phần thân
    /// `@ViewBuilder` chỉ dùng `if let` — khớp đúng lối viết của các view khác trong repo.
    private var currentCollectionId: String? {
        if case .collection(let id) = target.mode { return id }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            BookContinueReadingStrip(book: book) { emit(.continueReading) }
            BookCollectionChipsRow(book: book, itemNoun: itemNoun)
            actionPanel
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .padding(.bottom, 16)
        .task(id: book.bookId) {
            // Ô "Tập đã tải" của phim đọc tóm tắt từ `VideoOfflineLibrary`.
            if ExtensionContentKind.resolve(packageId: book.extensionPackageId) == .video {
                VideoOfflineLibrary.shared.refresh(bookId: book.bookId)
            }
        }
    }

    // MARK: - Phần đầu

    /// Chi tiết chỉ mở được khi truyện có nguồn để mở: đúng điều kiện của hàng "Xem chi tiết" cũ.
    /// Phim / âm thanh thì không (1.3.737): bấm đã mở thẳng màn xem / màn nghe, trang Chi tiết không có lối vào từ đây.
    private var canOpenDetail: Bool {
        guard !BookContentKindResolver.kind(bookId: book.bookId, packageId: book.extensionPackageId).opensDirectly else { return false }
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
    /// hàng nút (?, Chi tiết sách, Kệ) nằm **trên** ở góc dưới phải. Nút là *sibling* của vùng có cử chỉ chứ không
    /// phải con của nó (gắn `overlay` lên vùng có cử chỉ là để hai bên tranh nhau cùng một cú chạm).
    ///
    /// Từ 1.3.607: trạng thái ghim là `CoverPinBadge` ở góc trên trái bìa (thay dòng "Đang ghim đầu kệ"). Từ 1.3.610:
    /// hàng nút ở đáy thay cho cột bên phải — tên/tác giả chiếm hết bề ngang, cột chữ chừa sẵn `actionRowHeight` ở đáy để
    /// chữ không chạm nút. Từ 1.3.1195 bìa 46×64 (trước 86×120), nút "?" (trước ở tiêu đề mục "Truyện") đứng đầu hàng nút.
    @ViewBuilder
    private var header: some View {
        ZStack(alignment: .bottomTrailing) {
            headerTappableContent
            HStack(spacing: 2) {
                SectionHelpButton(accessibilityLabel: "Giải thích tuỳ chọn \(itemNoun)", texts: [Text(headerHint), Text(collectionHint)])
                bookInfoButton
                shelfToggleButton
            }
        }
    }

    private var collectionHint: String {
        "Bộ sưu tập: dấu × trên chip bỏ \(itemNoun) khỏi bộ đó (không xoá khỏi kệ sách), \"+ Bộ sưu tập\" thêm vào bộ có sẵn hoặc tạo bộ mới."
    }

    @ViewBuilder
    private var headerTappableContent: some View {
        HStack(alignment: .top, spacing: 12) {
            BookCoverView(bookId: book.bookId, coverUrl: book.coverUrl, width: Self.coverWidth, height: Self.coverHeight, host: book.host, extensionPackageId: book.extensionPackageId)
                .cornerRadius(5)
                // Ghim nhô nhẹ ra ngoài góc trên trái bìa — vẫn nằm trong lề của sheet.
                .overlay(alignment: .topLeading) {
                    if book.isPinned {
                        CoverPinBadge(diameter: 18)
                            .offset(x: -5, y: -5)
                    }
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(DisplayTextFormatter.titleCase(displayedTitle))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)

                if !book.author.isEmpty {
                    Text(DisplayTextFormatter.titleCase(displayedAuthor))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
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

    private static let coverWidth: CGFloat = 46
    private static let coverHeight: CGFloat = 64
    /// Chiều cao hàng nút (khung 30 của `bookInfoButton` / `shelfToggleButton` / nút "?").
    private static let actionRowHeight: CGFloat = 30

    /// Nút ⓘ mở popup "Chi tiết sách" (xem, sửa, đổi bìa), đặt cạnh nút thêm kệ ở góc dưới phải.
    @ViewBuilder
    private var bookInfoButton: some View {
        Button {
            emit(.bookInfo)
        } label: {
            Image(systemName: "info.circle")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Chi tiết sách")
    }

    /// Nút icon thêm/xóa kệ sách ở góc dưới phải phần đầu: sách + (trắng) / sách ✓ (xanh lá, như "Đã ở kệ" của Chi tiết —
    /// 1.3.1230 thay `bookmark.fill` / `bookmark.slash.fill` đỏ; icon giờ chỉ trạng thái nên không còn tô đỏ).
    @ViewBuilder
    private var shelfToggleButton: some View {
        Button {
            emit(book.isOnShelf ? .removeFromShelfOnly : .addToShelf)
        } label: {
            ShelfToggleFlowModifier.glyph(isOnShelf: book.isOnShelf).image(size: 20)
                .foregroundColor(book.isOnShelf ? .green : .white)
                .frame(width: 30, height: 30)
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

    // MARK: - Hành động

    /// Phần thao tác (1.3.1014, anh Bửu duyệt mockup — "sửa các option phía dưới bộ sưu tập thành dạng lưới"): dải
    /// "Chuyển sang nguồn …" (truyện mất nguồn, `BookActionStrip`), rồi lưới 4 cột (`BookActionTileGrid`, hàng cuối không đủ
    /// 4 ô thì căn giữa) — "Đổi nguồn" là ô đầu (1.3.1195, trước là dải riêng), ô xoá đỏ luôn đứng cuối; nhãn ô một dòng,
    /// nhãn đủ ở trợ năng (`full`). Thêm / bỏ kệ sách vẫn là nút ở phần đầu
    /// (`shelfToggleButton`). Loại nội dung suy lúc chạy: truyện tranh xuất CBZ/PDF, phim xuất tập đã tải; truyện / phim
    /// nhập từ file (`LocalMediaPackage`) không tải offline; âm thanh chưa có tải / xuất.
    @ViewBuilder
    private var actionPanel: some View {
        let kind = ExtensionContentKind.resolve(packageId: book.extensionPackageId)
        let isLocalMedia = LocalMediaPackage.isLocalMedia(packageId: book.extensionPackageId)
        // Chủ đề diễn đàn / bài báo (kể cả item forum / news của tiện ích khác loại): không đổi nguồn, không tải / xuất,
        // không dịch lại tên chương (plan 2026-12-10).
        let isForumNews = BookContentKindResolver.kind(bookId: book.bookId, packageId: book.extensionPackageId).isForumNews
        VStack(spacing: 8) {
            if !book.isLocalBook {
                MissingSourceRebindActionRows(book: book) { close() }
            }
            BookActionTileGrid {
                if !book.isLocalBook, !isForumNews {
                    tile(.changeSource, "Đổi nguồn", "arrow.triangle.2.circlepath")
                }
                if !book.isLocalBook {
                    tile(.openInBrowser, "Trình duyệt", "safari", full: "Mở trình duyệt")
                }
                if !isLocalMedia, kind != .audio, !isForumNews {
                    tile(.download, kind == .video ? "Tải video" : (kind == .comic ? "Tải ảnh" : "Tải truyện"), "arrow.down.circle",
                         full: kind == .video ? "Tải video offline" : (kind == .comic ? "Tải ảnh offline" : "Tải truyện"))
                }
                if let downloads = downloadedChaptersSubtitle(kind: kind, isLocalMedia: isLocalMedia, isForumNews: isForumNews) {
                    BookActionTile(title: kind == .video ? "Tập đã tải" : "Chương đã tải", systemImage: "folder", subtitle: downloads) {
                        emit(.manageDownloadedChapters)
                    }
                }
                if kind != .audio, !isForumNews {
                    tile(.exportEbook, kind == .video ? "Xuất video" : (kind == .comic ? "Xuất chương" : "Xuất ebook"), "square.and.arrow.up",
                         full: kind == .video ? "Xuất video đã tải" : (kind == .comic ? "Xuất chương đã tải" : "Xuất ebook"))
                }
                if !isForumNews {
                    tile(.retranslateChapterTitles, "Dịch tên", "arrow.clockwise.circle", full: "Dịch lại tên chương")
                }
                if canRecap {
                    BookActionTile(title: "Tóm tắt", systemImage: "text.append", accessibilityTitle: "Trước đó có gì?") {
                        openRecap()
                    }
                }
                // Album / phim ⇒ thêm mọi bài / tập vào playlist (ô tự tải mục lục + mở sheet chọn playlist).
                if let playlistKind = PlaylistKind(contentKind: BookContentKindResolver.kind(bookId: book.bookId, packageId: book.extensionPackageId)) {
                    PlaylistAddBookActionRow(book: book, kind: playlistKind)
                }
                if currentCollectionId != nil {
                    tile(.removeFromCurrentCollection, "Bỏ khỏi bộ", "folder.badge.minus", full: "Bỏ khỏi bộ sưu tập này")
                        .accessibilityHint("\(itemNoun.capitalized) vẫn ở trên kệ sách")
                }
                // Nguồn NSFW đã ẩn theo nguồn ⇒ không cần dấu riêng. Đọc dấu trong `body` ⇒ nhãn đổi ngay khi dấu đổi.
                if !RepositoryFilterPolicy.isNsfwSource(packageId: book.extensionPackageId) {
                    let marked = NsfwBookMarkStore.shared.isMarked(book.bookId)
                    tile(.toggleNsfwMark, marked ? "Bỏ NSFW" : "Gắn NSFW", marked ? "eye" : "eye.slash",
                         full: marked ? "Bỏ đánh dấu NSFW" : "Đánh dấu NSFW")
                }
                if target.mode == .history {
                    tile(.removeFromHistory, "Xoá lịch sử", "clock.badge.xmark", destructive: true)
                } else {
                    tile(.deleteBook, "Xoá", "trash.fill", destructive: true)
                }
            }
        }
    }

    /// "Trước đó có gì?": chỉ truyện chữ đã đọc qua chương đầu.
    private var canRecap: Bool {
        book.currentChapterIndex > 0 && BookContentKindResolver.kind(bookId: book.bookId, packageId: book.extensionPackageId) == .text
    }

    /// Mở thẳng, không qua `BookSheetAction`: sheet tóm tắt trình bày bằng UIKit nên màn gọi không phải giữ gì.
    private func openRecap() {
        let request = BookRecapRequest(
            bookId: book.bookId, packageId: book.extensionPackageId, chapterIndex: book.currentChapterIndex,
            chapterTitle: BookDisplayTranslation.chapterTitle(book.currentChapterTitle, BookDisplayTranslation.options(for: book))
        )
        let present = { BookRecapPresenter.present(request, onOpenChapter: nil) }
        if sheetActions.isPremeasured {
            sheetActions.dismissThen(present)
        } else {
            dismiss()
            present()
        }
    }

    /// Ô "Chương đã tải" (1.3.1364): truyện chữ / tranh có nguồn **đang cài** (nhập từ file hay tiện ích nguồn đã gỡ thì
    /// không — xoá là không tải lại được) và còn bản tải. Sheet đo trước chiều cao ⇒ đọc đĩa **đồng bộ** ở đây (một `stat` /
    /// một lượt đọc thư mục), không nạp sau khi mở; số chương truyện chữ nằm ở `ChapterStore` (actor) nên dòng phụ chỉ ghi
    /// dung lượng, đếm chương ở màn đó. File `.bin` ≤ một khối = coi như không còn gì: xoá hết chương vẫn sót khối đuôi lẻ
    /// không đục được (và byte mồ côi của chương từng ghi lại — truyện chỉ còn mấy byte đó thì ô vẫn hiện, màn báo trống).
    ///
    /// Phim ⇒ ô "Tập đã tải" (1.3.1366, thay ô đỏ "Xoá bản tải"): dòng phụ "5 tập · 2,3 GB" (chỉ có bản dở ⇒ chỉ dung
    /// lượng); phim mất nguồn **vẫn** có ô — file phim nặng, cần dọn được dù không tải lại được.
    private func downloadedChaptersSubtitle(kind: ExtensionContentKind, isLocalMedia: Bool, isForumNews: Bool) -> String? {
        guard !book.isLocalBook, !isLocalMedia, !isForumNews else { return nil }
        if kind == .video {
            let summary = VideoOfflineLibrary.shared.summary(bookId: book.bookId)
            guard summary.hasFiles else { return nil }
            let size = DownloadedChapterListing.formattedSize(summary.totalBytes)
            return summary.completedEpisodes.isEmpty ? size : "\(summary.completedEpisodes.count) tập · \(size)"
        }
        guard !MissingSourceRebindCoordinator.isMissingSource(book.extensionPackageId) else { return nil }
        switch kind {
        case .text:
            let bytes = BookBinManager.allocatedBinSize(bookId: book.bookId)
            return bytes > 4096 ? DownloadedChapterListing.formattedSize(bytes) : nil
        case .comic:
            let count = ComicOfflineStore.downloadedChapterIndexes(bookId: book.bookId).count
            return count > 0 ? "\(count) chương" : nil
        default:
            return nil
        }
    }

    private func tile(
        _ action: BookSheetAction, _ title: String, _ icon: String, full: String? = nil, destructive: Bool = false
    ) -> BookActionTile {
        BookActionTile(title: title, systemImage: icon, accessibilityTitle: full, isDestructive: destructive) {
            emit(action)
        }
    }

    /// Đóng sheet **trước**, phát hành động sau. Nhiều hành động mở tiếp một sheet khác (`TaskOptionsSheet`,
    /// `BookInfoSheet`) hoặc một navigation; phát ngay trong lúc sheet này còn đang đóng làm hai lớp trình bày chọi nhau
    /// và lớp mới không hiện — cùng lý do với `NotificationInboxView(onOpenBook:)` ở `ShelfView`. Sheet đo trước (UIKit) ⇒
    /// phát khi đã đóng **xong**, trước `onDismiss` của nơi trình bày (nơi đó mở trình duyệt / reader đã xếp hàng).
    private func emit(_ action: BookSheetAction) {
        if action == .togglePin {
            onAction(action)
            return
        }
        let handler = onAction
        if sheetActions.isPremeasured {
            sheetActions.dismissThen { handler(action) }
            return
        }
        dismiss()
        DispatchQueue.main.async {
            handler(action)
        }
    }

    /// Sheet đo trước ⇒ nơi trình bày đóng; đường `.sheet` cũ ⇒ `dismiss()` của SwiftUI.
    private func close() {
        if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() }
    }
}
