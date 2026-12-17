import SwiftUI

/// Chọn / xoá của màn "Chương đã tải" / "Tập đã tải". Việc xoá thật ở `DownloadedChapterCoordinator` /
/// `DownloadedEpisodeCoordinator` (service); ở đây chỉ hỏi lại, chặn lúc đang có tác vụ tải / xuất và báo toast.
extension DownloadedChaptersView {

    func reload() async {
        let result: DownloadedChapterListing
        if isVideo {
            result = await DownloadedEpisodeCoordinator.listing(bookId: book.bookId, packageId: book.extensionPackageId)
        } else {
            result = await DownloadedChapterCoordinator.listing(
                bookId: book.bookId,
                packageId: book.extensionPackageId,
                isComic: isComic,
                currentIndex: readingIndex
            )
        }
        guard !Task.isCancelled else { return }
        listing = result
        selected.formIntersection(Set(result.items.lazy.filter(\.isDeletable).map(\.index)))
    }

    // MARK: - Chọn

    var allVisibleSelected: Bool {
        let visible = visibleItems.filter(\.isDeletable)
        return !visible.isEmpty && visible.allSatisfy { selected.contains($0.index) }
    }

    func toggleSelectAll() {
        let visible = Set(visibleItems.lazy.filter(\.isDeletable).map(\.index))
        if allVisibleSelected {
            selected.subtract(visible)
        } else {
            selected.formUnion(visible)
        }
    }

    func exitSelection() {
        isSelecting = false
        selected.removeAll()
        anchorIndex = nil
    }

    func tap(_ item: DownloadedChapterListing.Item) {
        guard isSelecting, item.isDeletable else { return }
        if selected.contains(item.index) {
            selected.remove(item.index)
        } else {
            selected.insert(item.index)
        }
        anchorIndex = item.index
    }

    /// Chọn cả đoạn (theo thứ tự đang hiện) từ hàng chọn gần nhất tới hàng nhấn giữ; chưa có mốc / mốc đã khuất ⇒ chỉ chọn
    /// hàng đó. Ngoài chế độ chọn ⇒ vào chế độ chọn với hàng đó.
    func longPress(_ item: DownloadedChapterListing.Item) {
        guard item.isDeletable else { return }
        guard isSelecting else {
            isSelecting = true
            selected = [item.index]
            anchorIndex = item.index
            return
        }
        let visible = visibleItems
        guard let anchor = anchorIndex,
              let from = visible.firstIndex(where: { $0.index == anchor }),
              let to = visible.firstIndex(where: { $0.index == item.index }) else {
            selected.insert(item.index)
            anchorIndex = item.index
            return
        }
        for position in min(from, to)...max(from, to) where visible[position].isDeletable {
            selected.insert(visible[position].index)
        }
        anchorIndex = item.index
    }

    // MARK: - Xoá

    /// Một chương / tập: xoá ngay, không hỏi (🗑 hoặc vuốt trái).
    func deleteOne(_ item: DownloadedChapterListing.Item) {
        guard item.isDeletable else { return }
        perform(indices: [item.index], announces: false)
    }

    func requestBulkDelete() {
        guard !deletableItems.isEmpty, !isDeleting else { return }
        if let reason = busyReason {
            ToastManager.shared.show(message: reason, type: .info)
            return
        }
        isConfirmingDelete = true
    }

    /// Lý do chưa xoá được: truyện đang tải / xuất; phim chỉ chặn khi đang xuất video (tập đang tải tự bị bỏ qua).
    private var busyReason: String? {
        if isVideo {
            return DownloadedEpisodeCoordinator.isExporting(bookId: bookId)
                ? DownloadedEpisodeCoordinator.Failure.busy.localizedDescription : nil
        }
        return DownloadedChapterCoordinator.hasActiveTask(bookId: bookId)
            ? DownloadedChapterCoordinator.Failure.busy.localizedDescription : nil
    }

    func deleteConfirmed() {
        let indices = selected.isEmpty ? deletableItems.map(\.index) : Array(selected)
        perform(indices: indices, announces: true)
    }

    private func perform(indices: [Int], announces: Bool) {
        guard !isDeleting, !indices.isEmpty else { return }
        isDeleting = true
        let comic = isComic
        let video = isVideo
        let itemNoun = noun
        Task { @MainActor in
            defer { isDeleting = false }
            do {
                let removedIndices: [Int]
                if video {
                    removedIndices = try await DownloadedEpisodeCoordinator.remove(bookId: bookId, indices: indices)
                } else {
                    removedIndices = try await DownloadedChapterCoordinator.remove(
                        bookId: bookId, indices: indices, isComic: comic
                    ).removedIndices
                }
                let removed = Set(removedIndices)
                if let current = listing {
                    listing = DownloadedChapterListing(
                        items: current.items.filter { !removed.contains($0.index) },
                        chapterCount: current.chapterCount,
                        currentChapterTitle: current.currentChapterTitle
                    )
                }
                selected.subtract(removed)
                if deletableItems.isEmpty { exitSelection() }
                if announces {
                    ToastManager.shared.show(message: "Đã xoá \(removed.count) \(itemNoun) đã tải", type: .success)
                }
                // Tập bắt đầu tải giữa lúc mở màn và lúc xoá bị bỏ qua ⇒ đọc lại để hàng của nó thành "Đang tải".
                if removed.count < indices.count { await reload() }
            } catch let failure as DownloadedChapterCoordinator.Failure {
                ToastManager.shared.show(message: failure.localizedDescription, type: .info)
            } catch let failure as DownloadedEpisodeCoordinator.Failure {
                ToastManager.shared.show(message: failure.localizedDescription, type: .info)
            } catch {
                AppLogger.shared.log("❌ [ChapterRemove] Xoá \(itemNoun) đã tải lỗi: \(error.localizedDescription)")
                ToastManager.shared.show(message: "Không xoá được: \(error.localizedDescription)", type: .error)
                await reload()
            }
        }
    }
}
