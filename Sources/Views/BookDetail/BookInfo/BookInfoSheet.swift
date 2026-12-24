import SwiftData
import SwiftUI

/// Popup **"Chi tiết sách"** (1.3.1422, anh Bửu duyệt mockup https://claude.ai/artifact/2c5Mzhb2eAdrkvEgXCA96R): xem / chép tên,
/// tác giả (bản hiển thị + bản gốc), số chương, link nguồn, chương đang đọc; xoá mọi chương đã tải. Thay hẳn sheet "Sửa thông
/// tin truyện" cũ: ✎ sửa tên gốc / tác giả gốc tại chỗ; đang sửa thì chạm bìa ⇒ popup đổi ảnh (`BookCoverChangePopup`).
///
/// - Mở từ: nút ⓘ của sheet tuỳ chọn truyện (mọi loại nội dung), ngăn kéo `…` của Reader, màn đọc tranh và Chi tiết.
/// - Trình bày qua `.bookInfoSheet(item:)`. Sheet đo trước ⇒ thân là `VStack`; số liệu nạp **sau** khi mở nên hàng giữ chỗ
///   bằng "…" chứ không thêm / bớt hàng.
/// - Truyện nhập từ file: không có hàng link, không có nút xoá (không tải lại được). Diễn đàn / tin tức: không có hàng chương.
/// - `@MainActor`: đọc `Book` và gọi coordinator trên main.
/// - Các hàng ở `BookInfoSheet+Rows`, thao tác ở `BookInfoSheet+Actions`.
@MainActor
struct BookInfoSheet: View {
    struct BrowserLink: Identifiable {
        let url: String
        var id: String { url }
    }

    let request: BookInfoSheetRequest
    @Binding var coversScreen: Bool

    @Environment(\.modelContext) var modelContext

    @State var stats: BookInfoStats?
    @State var isEditing = false
    @State var titleInput = ""
    @State var authorInput = ""
    @State var errorMessage = ""
    @State var showingCoverPopup = false
    @State var browserLink: BrowserLink?
    @State var isConfirmingDelete = false
    @State var isDeleting = false

    let kind: ExtensionContentKind

    init(request: BookInfoSheetRequest, coversScreen: Binding<Bool>) {
        self.request = request
        _coversScreen = coversScreen
        kind = BookContentKindResolver.kind(bookId: request.bookId, packageId: request.packageId)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSheetTitleBar(sheetTitle) { headerButtons }
            identityCard
            if !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundColor(.red)
            }
            if showsStatsCard { statsCard }
            if showsDeleteButton { deleteButton }
        }
        .glassSheetContentPadding()
        .task { await reloadStats() }
        .onChange(of: browserLink?.id) { _, link in coversScreen = link != nil || showingCoverPopup }
        .onChange(of: showingCoverPopup) { _, shown in coversScreen = shown || browserLink != nil }
        .bookCoverChangePopup(isPresented: $showingCoverPopup, book: request.book)
        .fullScreenCover(item: $browserLink) { link in
            BypassWebView(urlString: link.url, host: request.host)
        }
        .alert("Xoá \(stats?.deletableIndices.count ?? 0) \(unitNoun) đã tải?", isPresented: $isConfirmingDelete) {
            Button("Xoá", role: .destructive) { deleteDownloads() }
            Button("Huỷ", role: .cancel) {}
        } message: {
            Text("Danh sách \(unitNoun) và tiến độ vẫn giữ. Muốn xem khi không có mạng thì phải tải lại.")
        }
    }

    @ViewBuilder
    private var headerButtons: some View {
        if isEditing {
            HStack(spacing: 18) {
                Button("Huỷ") { isEditing = false; errorMessage = "" }
                    .headerTextButton()
                    .foregroundStyle(.primary)
                Button("Lưu", action: saveInfo)
                    .headerTextButton()
                    .disabled(titleInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        } else if request.book != nil {
            Button(action: beginEditing) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                    .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Sửa thông tin")
        }
    }

    // MARK: - Dữ liệu hiển thị

    var rawTitle: String { request.book?.title ?? request.title }
    var rawAuthor: String { request.book?.author ?? request.author }

    var displayOptions: BookDisplayTranslation.Options {
        BookDisplayTranslation.listOptions(bookId: request.bookId, packageId: request.packageId)
    }

    private var sheetTitle: String {
        switch kind {
        case .text, .comic, .unsupported: return "Chi tiết sách"
        case .video, .audio, .forum, .news: return "Chi tiết \(kind.shelfItemNoun)"
        }
    }

    /// "chương" / "tập" / "bài".
    var unitNoun: String {
        switch kind {
        case .video: return "tập"
        case .audio: return "bài"
        case .text, .comic, .forum, .news, .unsupported: return "chương"
        }
    }

    var isImportedFile: Bool {
        LocalMediaPackage.isLocalMedia(packageId: request.packageId)
            || request.packageId.lowercased() == "local"
            || request.book?.isLocalBook == true
    }

    var sourceLink: String {
        guard !isImportedFile else { return "" }
        return BookInfoStats.webLink(request.detailUrl, host: request.host, packageId: request.packageId)
    }

    private var showsStatsCard: Bool { !kind.isForumNews || !sourceLink.isEmpty }

    /// Loại tải được và có nguồn để tải lại.
    var supportsDownloads: Bool { !isImportedFile && !kind.isForumNews && kind != .audio }

    /// Tiện ích nguồn đã gỡ ⇒ xoá là mất hẳn, nên ẩn nút (cùng luật ô "Chương đã tải"); phim vẫn cho dọn vì file nặng.
    private var showsDeleteButton: Bool {
        supportsDownloads && (kind == .video || !MissingSourceRebindCoordinator.isMissingSource(request.packageId))
    }

    /// Chương đang đọc; `nil` = chưa đọc.
    var readingIndex: Int? {
        if let open = request.openChapterIndex { return open }
        guard let book = request.book,
              book.isHistory || book.currentChapterIndex > 0 || book.currentChapterPage > 0 else { return nil }
        return book.currentChapterIndex
    }
}
