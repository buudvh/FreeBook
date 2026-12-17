import SwiftUI

/// Bản tải của mục lục màn đọc truyện tranh (1.3.1368, anh Bửu: "Thêm vào" — nút 📁 + nút tải ở đáy như mục lục Reader
/// 1.3.1364): nút ⤓ "Tải ảnh offline" ở header đổi thành 📁 "Chương đã tải", việc tải xuống ở nút "Tải xuống N chương" đáy
/// danh sách. Cả hai mở **đúng** sheet của Reader / sheet nhấn giữ (`TaskOptionsSheet`, `DownloadedChaptersView`) — không
/// nhân đôi luồng tải / xoá ở đây.
extension ComicChapterListSheet {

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
                showingDownloadedChapters = true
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
            showingDownloadOptions = true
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

    /// Màn "Chương đã tải" phủ lên mục lục (mục lục đứng yên), nền tối như mục lục; mốc "Chọn N chương trước" = chương đang
    /// mở của màn đọc. Xoá xong dấu đã tải của mục lục tự bỏ qua sự kiện của `ComicOfflineStore`.
    @ViewBuilder
    var downloadedChaptersSheet: some View {
        if let book {
            DownloadedChaptersView(
                book: book,
                palette: Self.palette,
                background: Self.theme.backgroundColor,
                currentChapterIndex: currentIndex
            )
            .presentationDetents([.fraction(0.88)])
            .presentationDragIndicator(.visible)
            .preferredColorScheme(.dark)
        }
    }
}
