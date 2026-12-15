import Foundation

/// "Tự bỏ qua mở đầu / kết thúc" (công tắc theo tiện ích ở ngăn kéo `⋯`, `VideoAutoSkipPreferenceStore`, mặc định tắt) —
/// dùng `timeSkips` của track (bản tải lấy từ manifest), cùng dữ liệu với nút "Bỏ qua" (`VideoSkipSegmentButton`).
///
/// Tick 0,5 giây (`handleTick`) gọi `autoSkipIfNeeded` **trước** `updateSkipTarget`. Chỉ tự bỏ khi:
/// - phim native đang phát (không nhúng trang, không đang dừng);
/// - đầu phát vừa **đi vào** đoạn (cách đầu đoạn ≤ `autoSkipEntryWindowSeconds`) — người dùng tự kéo vào giữa đoạn thì để
///   yên, nút "Bỏ qua" vẫn còn;
/// - đoạn rõ loại (`VideoSkipSegmentKind`: mở đầu / kết thúc theo vị trí trong tập) — không rõ loại ⇒ chỉ còn nút;
/// - công tắc của tiện ích đang bật (đọc lúc này nên đổi công tắc là có tác dụng ngay);
/// - đoạn chưa xử lý trong tập này (`VideoAutoSkipMemory` — một lần mỗi tập, kể cả sau "Xem lại").
///
/// Mở đầu ⇒ tua tới cuối đoạn + chip "Đã bỏ qua mở đầu · Xem lại". Kết thúc ⇒ khi hết tập app sẽ tự sang tập kế / mục kế
/// của playlist (`canPlayNext`, không hẹn giờ "Hết tập") thì sang luôn bằng đúng nhánh hết tập (`advanceAfterEpisodeEnded`);
/// không thì tua tới cuối đoạn + chip "Đã bỏ qua kết thúc · Xem lại" (đoạn sát cuối tập ⇒ hết tập tự nhiên, chuỗi hết tập
/// như cũ: hẹn giờ, tự sang phim đề xuất…).
extension VideoPlaybackSession {
    /// Đầu phát phải cách đầu đoạn tối đa chừng này thì mới tính là "vừa vào đoạn" (tick 0,5 s, nhấn giữ 2× ⇒ ~1 s).
    static let autoSkipEntryWindowSeconds: Double = 3

    /// `true` ⇒ đã tua / sang tập, phần còn lại của tick bỏ qua (giây của tick đã cũ).
    @discardableResult
    func autoSkipIfNeeded(at seconds: Double) -> Bool {
        guard !timeSkips.isEmpty, isPlaying, hasPlayableItem, let launch else { return false }
        let milliseconds = seconds * 1000
        guard let skip = timeSkips.first(where: { milliseconds >= Double($0.fromMs) && milliseconds < Double($0.toMs) }),
              milliseconds - Double(skip.fromMs) <= Self.autoSkipEntryWindowSeconds * 1000,
              let kind = VideoSkipSegmentKind.classify(skip, durationSeconds: durationSeconds),
              VideoAutoSkipPreferenceStore.isEnabled(packageId: launch.extensionPackageId),
              autoSkipMemory.claim(skip, openGeneration: openGeneration, episodeIndex: currentEpisodeIndex) else {
            return false
        }
        let fromSeconds = Double(skip.fromMs) / 1000
        let toSeconds = Double(skip.toMs) / 1000
        let range = "\(Int(fromSeconds))–\(Int(toSeconds))s / \(Int(durationSeconds))s"
        switch kind {
        case .opening:
            AppLogger.shared.log("⏭️ [VideoPlayer] Tự bỏ qua mở đầu (\(range)) tập \(currentEpisodeIndex) ⇒ tua tới \(Int(toSeconds))s")
            seek(to: toSeconds)
            seekChip.show(.skippedOpening, targetSeconds: fromSeconds)
        case .ending where canPlayNext && !sleepTimer.stopsAtEndOfItem:
            let inPlaylist = isInPlaylistMode
            AppLogger.shared.log("⏭️ [VideoPlayer] Tự bỏ qua kết thúc (\(range)) tập \(currentEpisodeIndex) ⇒ sang \(inPlaylist ? "mục kế của playlist" : "tập kế")")
            let generation = loadGeneration
            advanceAfterEpisodeEnded()
            // Đã nạp tập kế của chính phim này (thường hoặc playlist cùng phim) ⇒ item cũ bị thay khi còn phát nên AVPlayer
            // không báo `.paused` (khác hết tập tự nhiên): hạ `wasPlaying` để lần `.playing` đầu của tập mới chạy khối bắt đầu
            // phát (dòng báo, `videoItemDidStartPlaying` của playlist). `prepareForNewLoad` / `playPlaylistEpisode` đã xoá
            // dòng báo ⇒ đặt sau. Playlist sang phim khác: `open` của phim đó tự dựng lại trạng thái, không báo.
            if loadGeneration != generation {
                wasPlaying = false
                pendingStartNotice = "Đã bỏ qua kết thúc tập trước"
            }
        case .ending:
            AppLogger.shared.log("⏭️ [VideoPlayer] Tự bỏ qua kết thúc (\(range)) tập \(currentEpisodeIndex), không có tập kế để sang ⇒ tua tới \(Int(toSeconds))s")
            seek(to: toSeconds)
            seekChip.show(.skippedEnding, targetSeconds: fromSeconds)
        }
        return true
    }

    /// Nút của chip (`VideoPlayerStage`): "Xem lại" ⇒ tua về đầu đoạn vừa bỏ (đoạn đã đánh dấu nên không tự bỏ lại, nút
    /// "Bỏ qua" hiện lại như thường); "Xem từ đầu" (chip "Tiếp tục từ …" của lượt mở) ⇒ tua về 0 — công tắc tự bỏ qua đang
    /// bật thì đoạn mở đầu sát giây 0 lại được tự bỏ như lần xem đầu. Chỉ tua — đang dừng thì vẫn dừng.
    func performSeekChipAction(_ id: Int) {
        guard let chip = seekChip.take(id) else { return }
        AppLogger.shared.log("⏪ [VideoPlayer] Chip «\(chip.actionTitle)» ⇒ tua về \(Int(chip.targetSeconds))s")
        seek(to: chip.targetSeconds)
    }
}
