import Foundation

/// Liệt kê và xoá **bản tải từng chương** của một truyện — màn "Chương đã tải" (1.3.1364, anh Bửu: "quản lý được các
/// chương đã tải (có thể xoá từng chương hoặc xoá hết, xoá nhiều chương)"). Truyện chữ lẫn truyện tranh; phim là màn "Tập
/// đã tải" cùng giao diện, phần dịch vụ ở `DownloadedEpisodeCoordinator` (1.3.1366).
///
/// Xoá = chương **vẫn ở mục lục**, chỉ mất bản trên máy (mở lại là tải lại từ nguồn, tiến độ đọc giữ). Truyện nhập từ file
/// hoặc tiện ích nguồn đã gỡ không tải lại được ⇒ hai lối vào ẩn với nó (`BookActionSheet`, `ReaderChapterListView`);
/// service không tự chặn.
///
/// Truyện chữ — thứ tự cố ý:
/// 1. `flush` lệnh ghi chương đang chờ của truyện (ghi sau lúc bỏ cờ là chương sống lại như chưa xoá).
/// 2. Bỏ cờ đã tải trong **một** transaction (`ChapterStore.markChaptersUncached`, phát sự kiện "đã xoá") + bỏ bản trong RAM.
/// 3. Đọc lại mục lục, lấy đoạn byte các chương **còn** tải; lỗ = đoạn của chương vừa xoá trừ đoạn còn dùng.
/// 4. Đục lỗ file `.bin` (`BookBinManager.punchHoles`) — không dời byte nào nên các đường đọc / ghi đang chạy (Reader, TTS,
///    tải lẻ, AI quét tên) không lệch offset; ai đọc trúng vùng vừa đục nhận lỗi "chương đã bị xoá" (có byte 0) rồi tải lại.
///    Chỉ phần thẳng khối bị đục ⇒ đầu / đuôi lẻ của đoạn giữ lại tới khi xoá cả truyện.
///    App chết giữa 2 và 4 ⇒ chỉ chưa trả dung lượng, dữ liệu vẫn đúng.
///
/// Đang có tác vụ tải / xuất (chờ hoặc chạy) của truyện ⇒ từ chối (`Failure.busy`): tác vụ xuất đọc chương đang bị xoá.
enum DownloadedChapterCoordinator {
    enum Failure: LocalizedError {
        case busy
        case storeUnavailable

        var errorDescription: String? {
            switch self {
            case .busy: return "Dừng tải / xuất truyện này trước khi xoá"
            case .storeUnavailable: return "Không đọc được mục lục trên máy"
            }
        }
    }

    struct Outcome: Sendable {
        let removedIndices: [Int]
        /// Byte đĩa đã trả (truyện chữ: phần đục được; truyện tranh: dung lượng thư mục ảnh đã xoá).
        let reclaimedBytes: Int64
    }

    /// Tác vụ tải / xuất của truyện đang chờ hoặc đang chạy (cùng luật `StaleBookCleanupCoordinator`).
    @MainActor
    static func hasActiveTask(bookId: String) -> Bool {
        DownloadManager.shared.tasks.contains {
            $0.bookId == bookId && ($0.status == .pending || $0.status == .running)
        }
    }

    // MARK: - Liệt kê

    /// `currentIndex`: chương đang đọc — kèm tên của nó vào kết quả (dòng "Đang đọc: …").
    static func listing(bookId: String, packageId: String, isComic: Bool, currentIndex: Int? = nil) async -> DownloadedChapterListing {
        let toc = ((try? await ChapterStore.shared.fetchOrderedTOC(bookId: bookId)) ?? []).filter { !$0.isSection }
        let options = ChineseTextPipeline.options(bookId: bookId, packageId: packageId)
        return await Task.detached(priority: .userInitiated) {
            let sizes: [Int: Int64]
            if isComic {
                sizes = ComicOfflineStore.chapterSizes(bookId: bookId)
            } else {
                var textSizes: [Int: Int64] = [:]
                for chapter in toc where chapter.isCached && chapter.length > 0 {
                    textSizes[chapter.index] = chapter.length
                }
                sizes = textSizes
            }
            var items: [DownloadedChapterListing.Item] = []
            items.reserveCapacity(sizes.count)
            var currentTitle: String? = nil
            for chapter in toc {
                if chapter.index == currentIndex {
                    let shown = ChineseTextPipeline.chapterTitle(chapter.title, storedTranslation: chapter.titleTrans, options)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    currentTitle = shown.isEmpty ? "Chương \(chapter.index + 1)" : shown
                }
                guard let bytes = sizes[chapter.index] else { continue }
                let shown = ChineseTextPipeline.chapterTitle(chapter.title, storedTranslation: chapter.titleTrans, options)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                items.append(DownloadedChapterListing.Item(
                    index: chapter.index,
                    title: shown.isEmpty ? "Chương \(chapter.index + 1)" : shown,
                    bytes: bytes
                ))
            }
            return DownloadedChapterListing(items: items, chapterCount: toc.count, currentChapterTitle: currentTitle)
        }.value
    }

    // MARK: - Xoá

    static func remove(bookId: String, indices: [Int], isComic: Bool) async throws -> Outcome {
        guard !indices.isEmpty else { return Outcome(removedIndices: [], reclaimedBytes: 0) }
        if await hasActiveTask(bookId: bookId) { throw Failure.busy }
        let bookHash = String(Chapter.hashUrl(bookId).prefix(8))
        if isComic {
            let sizes = ComicOfflineStore.chapterSizes(bookId: bookId)
            let removed = ComicOfflineStore.deleteChapters(bookId: bookId, chapterIndexes: indices)
            let bytes = removed.reduce(Int64(0)) { $0 + (sizes[$1] ?? 0) }
            AppLogger.shared.log("🗑️ [ChapterRemove] bookIdHash: \(bookHash) | truyện tranh: xoá \(removed.count) chương, \(bytes / 1024) KB")
            return Outcome(removedIndices: removed, reclaimedBytes: bytes)
        }
        return try await removeText(bookId: bookId, indices: Set(indices), bookHash: bookHash)
    }

    private static func removeText(bookId: String, indices: Set<Int>, bookHash: String) async throws -> Outcome {
        _ = await ChapterContentRepository.shared.flush(bookId: bookId)
        guard let before = try? await ChapterStore.shared.fetchOrderedTOC(bookId: bookId) else {
            throw Failure.storeUnavailable
        }
        let targets = before.filter { indices.contains($0.index) && $0.isCached && $0.length > 0 }
        guard !targets.isEmpty else { return Outcome(removedIndices: [], reclaimedBytes: 0) }

        let removedIndices = targets.map(\.index)
        try await ChapterStore.shared.markChaptersUncached(bookId: bookId, indices: removedIndices)
        for index in removedIndices {
            await ChapterContentRepository.shared.remove(bookId: bookId, chapterIndex: index)
        }

        // Đọc lại SAU khi bỏ cờ: chương vừa được ghi lại (hoặc trỏ chung đoạn byte) giữa hai lần đọc vẫn được giữ.
        let after = (try? await ChapterStore.shared.fetchOrderedTOC(bookId: bookId)) ?? before
        let kept = after
            .filter { $0.isCached && $0.length > 0 }
            .map { $0.offset..<($0.offset + $0.length) }
        let holes = FileHolePunchEngine.subtracting(
            targets.map { $0.offset..<($0.offset + $0.length) },
            keeping: kept
        )
        var reclaimed: Int64 = 0
        do {
            reclaimed = try await BookBinManager.shared.punchHoles(bookId: bookId, holes: holes)
        } catch {
            // Chương đã bỏ cờ ⇒ vẫn coi là xoá xong, chỉ chưa trả dung lượng.
            AppLogger.shared.log("❌ [ChapterRemove] bookIdHash: \(bookHash) | đục lỗ file .bin lỗi: \(error.localizedDescription)")
        }
        AppLogger.shared.log(
            "🗑️ [ChapterRemove] bookIdHash: \(bookHash) | truyện chữ: xoá \(removedIndices.count) chương, "
                + "\(holes.count) đoạn, trả \(reclaimed / 1024) KB"
        )
        return Outcome(removedIndices: removedIndices, reclaimedBytes: reclaimed)
    }
}
