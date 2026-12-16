import SwiftUI

/// Chọn / xoá của màn "Chương đã tải". Việc xoá thật ở `DownloadedChapterCoordinator` (service); ở đây chỉ hỏi lại, chặn
/// lúc đang có tác vụ tải / xuất và báo toast.
extension DownloadedChaptersView {

    func reload() async {
        let result = await DownloadedChapterCoordinator.listing(
            bookId: book.bookId,
            packageId: book.extensionPackageId,
            isComic: isComic
        )
        guard !Task.isCancelled else { return }
        listing = result
        selected.formIntersection(Set(result.items.map(\.index)))
    }

    // MARK: - Chọn

    var allVisibleSelected: Bool {
        let visible = visibleItems
        return !visible.isEmpty && visible.allSatisfy { selected.contains($0.index) }
    }

    func toggleSelectAll() {
        let visible = Set(visibleItems.map(\.index))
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
        guard isSelecting else { return }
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
        for position in min(from, to)...max(from, to) {
            selected.insert(visible[position].index)
        }
        anchorIndex = item.index
    }

    // MARK: - Xoá

    /// Một chương: xoá ngay, không hỏi (🗑 hoặc vuốt trái).
    func deleteOne(_ item: DownloadedChapterListing.Item) {
        perform(indices: [item.index], announces: false)
    }

    func requestBulkDelete() {
        guard !items.isEmpty, !isDeleting else { return }
        guard !DownloadedChapterCoordinator.hasActiveTask(bookId: bookId) else {
            ToastManager.shared.show(message: DownloadedChapterCoordinator.Failure.busy.localizedDescription, type: .info)
            return
        }
        isConfirmingDelete = true
    }

    func deleteConfirmed() {
        let indices = selected.isEmpty ? items.map(\.index) : Array(selected)
        perform(indices: indices, announces: true)
    }

    private func perform(indices: [Int], announces: Bool) {
        guard !isDeleting, !indices.isEmpty else { return }
        isDeleting = true
        let comic = isComic
        Task { @MainActor in
            defer { isDeleting = false }
            do {
                let outcome = try await DownloadedChapterCoordinator.remove(bookId: bookId, indices: indices, isComic: comic)
                let removed = Set(outcome.removedIndices)
                if let current = listing {
                    listing = DownloadedChapterListing(
                        items: current.items.filter { !removed.contains($0.index) },
                        chapterCount: current.chapterCount
                    )
                }
                selected.subtract(removed)
                if items.isEmpty { exitSelection() }
                if announces {
                    ToastManager.shared.show(message: "Đã xoá \(removed.count) chương đã tải", type: .success)
                }
            } catch let failure as DownloadedChapterCoordinator.Failure {
                ToastManager.shared.show(message: failure.localizedDescription, type: .info)
            } catch {
                AppLogger.shared.log("❌ [ChapterRemove] Xoá chương đã tải lỗi: \(error.localizedDescription)")
                ToastManager.shared.show(message: "Không xoá được: \(error.localizedDescription)", type: .error)
                await reload()
            }
        }
    }
}
