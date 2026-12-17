import SwiftUI

/// Nút tải **từng chương** của danh sách chương (1.3.334).
///
/// Cố ý **không** đi qua `ReaderViewModel.loadChapterContentFromExtension`: đường đó còn dịch cả
/// chương và dựng `[ParagraphItem]` để hiển thị, tức là trả giá CPU của việc *mở* chương cho một việc
/// chỉ cần *ghi nội dung xuống máy*. `ChapterContentRepository.load` đã tự ghi nền qua
/// `enqueueWrite`, nên chỉ cần gọi nó.
extension ReaderChapterListView {

    /// Chỉ truyện đã có trong kệ mới tải lẻ được: truyện đang xem online chưa có hàng `Book` để gắn
    /// nội dung vào, còn TXT nội bộ thì không có URL nào để tải.
    internal var canDownloadChapters: Bool {
        !isLocalTXTBook && ext != nil && localBook != nil
    }

    /// Truyện có nguồn **đang cài** (không phải nhập từ file, tiện ích chưa gỡ — xoá xong phải tải lại được) và đã có trong
    /// thư viện ⇒ có bản tải để quản lý.
    internal var canManageDownloadedChapters: Bool {
        guard !isLocalTXTBook, ext != nil, let localBook else { return false }
        return !localBook.isLocalBook
    }

    /// Nút 📁 "Chương đã tải" ở header (1.3.1364 — thay chỗ nút ⤓ "Tải truyện", nay ở đáy danh sách `downloadBar`).
    @ViewBuilder
    internal var downloadedChaptersButton: some View {
        if canManageDownloadedChapters {
            Button {
                showingDownloadedChapters = true
            } label: {
                Image(systemName: "folder")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(theme.textColor)
                    .frame(width: 32, height: 32)
            }
            .accessibilityLabel("Chương đã tải")
        }
    }

    /// Màn "Chương đã tải" phủ lên mục lục (mục lục đứng yên), màu theo nền đọc; xoá xong mục lục tự bỏ dấu ✓ qua sự kiện
    /// "đã xoá bản tải" của store.
    @ViewBuilder
    internal var downloadedChaptersSheet: some View {
        if let localBook {
            DownloadedChaptersView(
                book: localBook,
                palette: tocPalette,
                background: theme.backgroundColor,
                currentChapterIndex: currentChapterIndex
            )
            .presentationDetents([.fraction(0.88)])
            .presentationDragIndicator(.visible)
        }
    }

    /// Nút "Tải xuống N chương" ở đáy danh sách (1.3.1364, anh Bửu: "đem nút tải truyện xuống cuối danh sách chương"): mở
    /// **đúng** `TaskOptionsSheet` mà nhấn-giữ một truyện ở Kệ/Lịch sử vẫn mở, nên mọi tuỳ chọn (từ chương đang đọc, số
    /// chương, hiển thị trong kệ) và đường tải (`DownloadManager.enqueueTask`) không bị nhân đôi ở đây. Ẩn cùng điều kiện
    /// với nút tải lẻ: sheet cần một `Book` thật trong SwiftData.
    internal var downloadBar: some View {
        ReaderChapterDownloadBar(store: store) {
            showingDownloadOptions = true
        }
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    internal func downloadChapter(_ chapter: ReaderChapterRowState) {
        guard canDownloadChapters, let ext else { return }
        guard !chapter.isPlaceholder, !chapter.isCached else { return }

        let url = chapter.url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !url.isEmpty else {
            ToastManager.shared.show(message: "Chương này chưa có đường dẫn để tải", type: .error)
            return
        }

        let index = chapter.index
        guard !downloadingChapterIndices.contains(index) else { return }
        downloadingChapterIndices.insert(index)

        let container = modelContext.container
        let extensionInfo = TTSExtensionInfo(
            packageId: ext.packageId,
            localPath: ext.localPath,
            downloadUrl: ext.downloadUrl,
            configJson: ext.configJson
        )
        let title = chapter.title
        let fallbackHost = localBook?.host

        Task {
            defer { downloadingChapterIndices.remove(index) }

            await ChapterContentRepository.shared.configure(container: container)
            // Host của **đúng** hàng chương, không phải host của truyện: vài nguồn đổi domain giữa các
            // chương nên lấy sai host là bóc tách trượt.
            let row = try? await ChapterStore.shared.fetchChapter(bookId: bookId, index: index, url: url)

            do {
                _ = try await ChapterContentRepository.shared.load(
                    ChapterContentRequest(
                        bookId: bookId,
                        chapterIndex: index,
                        title: title,
                        url: url,
                        host: ExtensionHostResolver.chapterHost(chapterHost: row?.host, bookHost: fallbackHost, packageId: extensionInfo.packageId),
                        bookMetadata: nil,
                        extensionInfo: extensionInfo,
                        forceRefresh: false
                    )
                )
                store.markCached(index: index)
                ToastManager.shared.show(message: "Đã tải chương \(index + 1)", type: .success)
            } catch is CancellationError {
                return
            } catch {
                ToastManager.shared.show(
                    message: "Không tải được chương \(index + 1): \(error.localizedDescription)",
                    type: .error
                )
            }
        }
    }
}
