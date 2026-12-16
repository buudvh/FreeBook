import Foundation

/// Màn xem phim chuyển sang **feed dọc** khi phim là phim ngắn nhiều tập (`detail` trả `format: "short"` —
/// `ShortDramaBookStore`). Lần đầu mở một phim chưa có dấu, màn xem hiện thoáng qua rồi mới chuyển (anh Bửu chấp nhận,
/// 16/12): dấu chỉ biết khi `detail` về.
///
/// - Chỉ chuyển khi đã có danh sách tập (`phase == .ready`) — feed dựng tập từ `ChapterStore` hoặc mục lục vừa tải.
/// - Không chuyển khi lượt mở bị chặn (`shortDramaHandoffBlocked`): phim đang chạy trong phiên lúc mở màn (người dùng mở
///   lại từ hub / cửa sổ nhỏ), tự sang phim đề xuất, mục playlist, hoặc feed đang mở (màn xem này là của nút ⓘ).
/// - `markReady` hỏi chuyển **trước** khi tự phát ⇒ phim có dấu sẵn không phát ở màn xem rồi mới chuyển.
/// - `VideoWatchHandoffHost` nhận lượt chuyển (`acceptShortDramaHandoff`) hoặc từ chối (`declineShortDramaHandoff` ⇒ tự
///   phát như thường).
extension VideoWatchModel {
    /// `detail` vừa về: ghi / bỏ dấu phim ngắn nhiều tập của sách rồi xét chuyển sang feed.
    func noteShortDramaDetail(_ result: NovelDetailResult) {
        ShortDramaBookStore.shared.noteDetail(result, bookId: bookId, packageId: request.packageId)
        requestShortDramaHandoffIfNeeded()
    }

    /// Đặt `shortDramaHandoff` khi đủ điều kiện. Trả `true` khi vừa đặt (`markReady` khi đó bỏ lượt tự phát).
    @discardableResult
    func requestShortDramaHandoffIfNeeded() -> Bool {
        guard !shortDramaHandoffBlocked, shortDramaHandoff == nil, phase == .ready,
              autoNext == nil, playlistStart == nil,
              hasStoredTOC || !chapterResults.isEmpty,
              ShortDramaBookStore.shared.isShortDrama(bookId: bookId) else { return false }
        let target = resumeEpisode?.index ?? 0
        let seconds = target == request.episodeIndex ? request.initialSeconds : nil
        shortDramaHandoff = makeLaunch(episodeIndex: target, initialSeconds: seconds)
        AppLogger.shared.log("🎬 [ShortDrama] Màn xem phim chuyển sang feed dọc (bookId=\(bookId), tập \(target))")
        return true
    }

    /// Màn nhận lượt chuyển: phim đang phát ở màn này thì dừng phiên (lưu tiến độ) và feed mở đúng tập + giây đang xem;
    /// huỷ mọi lượt tải còn bay (màn xem không còn hiện).
    func acceptShortDramaHandoff() -> BookContentLaunch? {
        guard var launch = shortDramaHandoff else { return nil }
        shortDramaHandoff = nil
        shortDramaHandoffBlocked = true
        if ownsSession {
            // Phiên còn nạp ⇒ `currentSeconds` = 0, giây sắp tua nằm ở giây chờ — `resumePointForReload` lấy đúng cả hai.
            let seconds = session.resumePointForReload()
            let resume = seconds > ShortDramaFeedSource.minimumResumeSeconds ? seconds : 0
            launch = makeLaunch(episodeIndex: session.currentEpisodeIndex, initialSeconds: resume)
            session.stop()
        }
        cancel()
        return launch
    }

    /// Màn không chuyển được (feed khác đang mở) ⇒ ở lại màn xem, tự phát như thường.
    func declineShortDramaHandoff() {
        guard shortDramaHandoff != nil else { return }
        shortDramaHandoff = nil
        shortDramaHandoffBlocked = true
        AppLogger.shared.log("⚠️ [ShortDrama] Feed đang mở ⇒ phim ngắn nhiều tập ở lại màn xem phim (bookId=\(bookId))")
        considerAutoplay()
    }
}
