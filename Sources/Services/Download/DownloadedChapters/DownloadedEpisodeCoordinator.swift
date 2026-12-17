import Foundation

/// Liệt kê và xoá **bản tải từng tập** của một phim — màn "Tập đã tải" (1.3.1366, anh Bửu: "Sửa lại phần video quản lý
/// video đã tải như chương đã tải", duyệt mockup). Cùng màn với "Chương đã tải" (`DownloadedChaptersView` tự đổi chữ theo
/// loại), khác ở:
/// - Danh sách = mọi thư mục tập dưới `videos/` (`VideoOfflineStore.episodeEntries`): trọn vẹn (manifest — kèm mức đã tải),
///   **bản dở** (xoá được, để dọn hết dung lượng như ô "Xoá bản tải" cũ) và **đang tải** (`VideoOfflineLibrary`, không xoá
///   được). Thư mục của tập không còn trong mục lục vẫn liệt kê (tên theo manifest / "Tập N") để dọn được.
/// - Đang tải phim này **không** chặn: tải phim mất hàng giờ, tập đã xem vẫn xoá được; chỉ tập đang tải bị bỏ qua
///   (`VideoOfflineLibrary.deleteEpisodes`). Đang **xuất video** của phim ⇒ từ chối (`Failure.busy`): tác vụ xuất đọc file tập.
/// - Tập đang phát từ bản tải ⇒ trình phát chuyển sang trực tuyến trước khi xoá (`VideoPlaybackSession.releaseOfflineCopies`).
///
/// Xoá = tập **vẫn ở danh sách tập**, xem lại là phát trực tuyến. Phim nhập từ file không có lối vào (xoá là mất phim);
/// phim mà tiện ích nguồn đã gỡ vẫn vào được để dọn dung lượng (file phim nặng).
enum DownloadedEpisodeCoordinator {
    enum Failure: LocalizedError {
        case busy

        var errorDescription: String? {
            switch self {
            case .busy: return "Dừng xuất video này trước khi xoá"
            }
        }
    }

    /// Tác vụ xuất video của phim đang chờ hoặc đang chạy.
    @MainActor
    static func isExporting(bookId: String) -> Bool {
        DownloadManager.shared.tasks.contains {
            $0.bookId == bookId && $0.taskType == .exportVideo && ($0.status == .pending || $0.status == .running)
        }
    }

    // MARK: - Liệt kê

    @MainActor
    static func listing(bookId: String, packageId: String) async -> DownloadedChapterListing {
        let toc = ((try? await ChapterStore.shared.fetchOrderedTOC(bookId: bookId)) ?? []).filter { !$0.isSection }
        let options = ChineseTextPipeline.options(bookId: bookId, packageId: packageId)
        let downloading = Set(
            VideoOfflineLibrary.shared.downloadingEpisodes.lazy.filter { $0.bookId == bookId }.map(\.episodeIndex)
        )
        return await Task.detached(priority: .userInitiated) {
            let titles = Dictionary(
                toc.map { ($0.index, ChineseTextPipeline.chapterTitle($0.title, storedTranslation: $0.titleTrans, options)) },
                uniquingKeysWith: { first, _ in first }
            )
            let items = VideoOfflineStore.episodeEntries(bookId: bookId).map { entry -> DownloadedChapterListing.Item in
                let shown = (titles[entry.index] ?? entry.manifest?.episodeTitle ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let status: DownloadedChapterListing.Item.Status
                if downloading.contains(entry.index) {
                    status = .downloading
                } else {
                    status = entry.manifest == nil ? .partial : .complete
                }
                return DownloadedChapterListing.Item(
                    index: entry.index,
                    title: shown.isEmpty ? "Tập \(entry.index + 1)" : shown,
                    bytes: entry.bytes,
                    detail: entry.manifest?.qualityLabel ?? "",
                    status: status
                )
            }
            return DownloadedChapterListing(items: items, chapterCount: toc.count)
        }.value
    }

    // MARK: - Xoá

    /// Xoá bản tải các tập (trọn vẹn hoặc dở). Trả các tập đã xoá — tập đang tải bị bỏ qua.
    @MainActor
    static func remove(bookId: String, indices: [Int]) async throws -> [Int] {
        guard !isExporting(bookId: bookId) else { throw Failure.busy }
        let targets = Set(indices)
        let session = VideoPlaybackSession.shared
        session.releaseOfflineCopies(bookId: bookId, episodeIndexes: targets)
        let removed = try await VideoOfflineLibrary.shared.deleteEpisodes(bookId: bookId, episodeIndexes: indices)
        session.noteOfflineCopiesRemoved(bookId: bookId, episodeIndexes: Set(removed))
        AppLogger.shared.log("🗑️ [EpisodeRemove] bookIdHash: \(Chapter.hashUrl(bookId).prefix(8)) | xoá \(removed.count)/\(indices.count) tập")
        return removed
    }
}
