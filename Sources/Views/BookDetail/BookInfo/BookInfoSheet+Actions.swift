import SwiftUI

/// Thao tác của popup "Chi tiết sách": nạp số liệu, sửa tên / tác giả, xoá chương đã tải.
extension BookInfoSheet {
    func reloadStats() async {
        // Truyện chưa lưu: chưa có gì trên máy, số chương lấy từ màn gọi.
        guard let book = request.book else { return }
        let loaded = await BookInfoStats.load(
            bookId: book.bookId,
            packageId: book.extensionPackageId,
            kind: kind,
            host: book.host,
            chapterIndex: readingIndex ?? book.currentChapterIndex
        )
        guard !Task.isCancelled else { return }
        stats = loaded
    }

    // MARK: - Sửa

    func beginEditing() {
        titleInput = rawTitle
        authorInput = rawAuthor
        errorMessage = ""
        isEditing = true
    }

    func saveInfo() {
        guard let book = request.book else { return }
        let title = titleInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let command = EditBookInfoCommand(
            bookId: book.bookId,
            title: title,
            author: authorInput.trimmingCharacters(in: .whitespacesAndNewlines),
            coverUrl: book.coverUrl
        )
        switch BookTransactionCoordinator.shared.updateBookInfo(command: command, recordsUserEdit: true, in: modelContext) {
        case .success:
            errorMessage = ""
            isEditing = false
            ToastManager.shared.show(message: "Đã lưu thông tin", type: .success)
        case .failure(let error):
            errorMessage = "Lỗi lưu thông tin: \(error.localizedDescription)"
        }
    }

    // MARK: - Xoá chương đã tải

    /// Đang tải / xuất truyện này thì báo ngay, không hỏi rồi mới từ chối (coordinator vẫn tự chặn lần nữa).
    func requestDelete() {
        let busyReason: String?
        if kind == .video {
            busyReason = DownloadedEpisodeCoordinator.isExporting(bookId: request.bookId)
                ? DownloadedEpisodeCoordinator.Failure.busy.localizedDescription : nil
        } else {
            busyReason = DownloadedChapterCoordinator.hasActiveTask(bookId: request.bookId)
                ? DownloadedChapterCoordinator.Failure.busy.localizedDescription : nil
        }
        if let busyReason {
            ToastManager.shared.show(message: busyReason, type: .info)
            return
        }
        isConfirmingDelete = true
    }

    func deleteDownloads() {
        guard !isDeleting, let indices = stats?.deletableIndices, !indices.isEmpty else { return }
        isDeleting = true
        Task { @MainActor in
            defer { isDeleting = false }
            do {
                let removed = try await BookInfoStats.removeDownloads(bookId: request.bookId, kind: kind, indices: indices)
                ToastManager.shared.show(message: "Đã xoá \(removed) \(unitNoun) đã tải", type: .success)
            } catch {
                AppLogger.shared.log("❌ [BookInfo] Xoá \(unitNoun) đã tải lỗi: \(error.localizedDescription)")
                ToastManager.shared.show(message: "Không xoá được: \(error.localizedDescription)", type: .error)
            }
            await reloadStats()
        }
    }
}
