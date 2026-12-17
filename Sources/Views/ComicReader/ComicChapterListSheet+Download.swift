import SwiftUI

/// Bản tải của mục lục màn đọc truyện tranh (1.3.1368, anh Bửu: "Thêm vào" — nút 📁 + nút tải ở đáy như mục lục Reader
/// 1.3.1364): nút ⤓ "Tải ảnh offline" ở header đổi thành 📁 "Chương đã tải", việc tải xuống ở nút "Tải xuống N chương" đáy
/// danh sách. Cả hai mở **đúng** sheet của Reader / sheet nhấn giữ (`TaskOptionsSheet`, `DownloadedChaptersView`) — không
/// nhân đôi luồng tải / xoá ở đây.
extension ComicChapterListSheet {

    /// Sheet con mở từ mục lục — màn đọc giữ cờ (`ComicReaderView.tocChildSheet`) và trình bày ở gốc nội dung sheet mục lục
    /// (`comicChapterListChildSheet`).
    enum ChildSheet: String, Identifiable {
        /// Nút 📁 "Chương đã tải" (1.3.1369).
        case downloadedChapters
        /// Nút "Tải xuống N chương" ⇒ `TaskOptionsSheet` (1.3.1374).
        case downloadOptions

        var id: String { rawValue }
    }

    /// Truyện đã lưu (sheet tải cần một `Book` thật), có mục lục, không nhập từ file (ảnh đã sẵn trên máy) — cùng điều kiện
    /// nút ⤓ cũ.
    var canDownloadChapters: Bool {
        guard let book, !chapters.isEmpty else { return false }
        return !LocalMediaPackage.isLocalMedia(packageId: book.extensionPackageId)
    }

    /// Thêm điều kiện nguồn **đang cài** (xoá xong phải tải lại được) — như `ReaderChapterListView.canManageDownloadedChapters`.
    var canManageDownloadedChapters: Bool {
        guard canDownloadChapters, let book, !book.isLocalBook else { return false }
        return !MissingSourceRebindCoordinator.isMissingSource(book.extensionPackageId)
    }

    /// Nút 📁 ở hàng nút header (giữa nút kệ và nút dịch lại tên chương ⇒ icon giữa khung).
    @ViewBuilder
    var downloadedChaptersButton: some View {
        if canManageDownloadedChapters {
            Button {
                onOpenChildSheet(.downloadedChapters)
            } label: {
                Image(systemName: "folder")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Self.theme.textColor)
                    .frame(width: 32, height: 32)
            }
            .accessibilityLabel("Chương đã tải")
        }
    }

    /// "Tải xuống N chương" (N = chương chưa có ảnh trên máy, không tính dòng nhóm); tải hết ⇒ "Đã tải hết M chương", mờ.
    /// Số đã tải theo `downloadedIndexes` của màn đọc — tự cập nhật khi chương tải xong / bị xoá.
    var downloadBar: some View {
        let total = readableChapterCount
        let remaining = chapters.reduce(0) { count, chapter in
            chapter.isSection || downloadedIndexes.contains(chapter.index) ? count : count + 1
        }
        return Button {
            onOpenChildSheet(.downloadOptions)
        } label: {
            Text(remaining == 0 ? "Đã tải hết \(total) chương" : "Tải xuống \(remaining) chương")
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .buttonStyle(.appFilled)
        .disabled(remaining == 0)
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }
}

extension View {

    /// Sheet con phủ lên mục lục truyện tranh (mục lục đứng yên):
    /// - `.downloadedChapters`: màn "Chương đã tải", nền tối như mục lục; mốc "Chọn N chương trước" = chương đang mở của màn
    ///   đọc. Xoá xong, dấu đã tải của mục lục tự bỏ qua sự kiện của `ComicOfflineStore`.
    /// - `.downloadOptions`: sheet tải (`TaskOptionsSheet`, như nhấn giữ một truyện ở Kệ / Lịch sử), nền kính.
    ///
    /// Gắn ở **gốc nội dung** sheet mục lục, cờ giữ ở `ComicReaderView` (ngoài cây của sheet mục lục). 1.3.1369 (anh Bửu:
    /// "mở chương đã tải từ mục lục truyện tranh thì bị lỗi mở lên nó tắt sheet chương đã tải"): 1.3.1368 giữ cờ trong
    /// `ComicChapterListSheet` và sheet con tự ép `.preferredColorScheme(.dark)` (mục lục Reader chạy được không có lớp
    /// này). 1.3.1374 (anh Bửu: "sheet tải của truyện tranh cũng bị lỗi tự đóng khi mở từ mục lục"): sheet tải không ép
    /// màu mà vẫn tự đóng khi cờ nằm trong mục lục ⇒ nghi phạm chính là chỗ giữ cờ (sheet mục lục của màn đọc tự ép
    /// `.preferredColorScheme(.dark)`, mục lục Reader không) — suy từ code, chưa xác nhận trên máy. Sheet con mới của mục
    /// lục này thêm case vào `ChildSheet`, đừng gắn `.sheet` trong `ComicChapterListSheet`. Đừng ép lại bằng
    /// `preferredColorScheme` ở đây: sheet mục lục đã tối, sheet con thừa hưởng; phần hệ thống trong màn chỉ cần
    /// `environment(\.colorScheme)`. Log `📁 [ComicTOC]` lúc mở / đóng.
    @MainActor
    func comicChapterListChildSheet(
        item: Binding<ComicChapterListSheet.ChildSheet?>,
        book: Book?,
        currentChapterIndex: Int
    ) -> some View {
        sheet(item: item) { child in
            if let book {
                switch child {
                case .downloadedChapters:
                    DownloadedChaptersView(
                        book: book,
                        palette: ComicChapterListSheet.palette,
                        background: ComicChapterListSheet.theme.backgroundColor,
                        currentChapterIndex: currentChapterIndex
                    )
                    .environment(\.colorScheme, .dark)
                    .presentationDetents([.fraction(0.88)])
                    .presentationDragIndicator(.visible)
                    .onAppear { AppLogger.shared.log("📁 [ComicTOC] Mở Chương đã tải (chương đang mở \(currentChapterIndex + 1))") }
                    .onDisappear { AppLogger.shared.log("📁 [ComicTOC] Đóng Chương đã tải") }
                case .downloadOptions:
                    TaskOptionsSheet(book: book, taskType: .download)
                        .appGlassSheet()
                        .onAppear { AppLogger.shared.log("📁 [ComicTOC] Mở sheet tải") }
                        .onDisappear { AppLogger.shared.log("📁 [ComicTOC] Đóng sheet tải") }
                }
            }
        }
    }
}
