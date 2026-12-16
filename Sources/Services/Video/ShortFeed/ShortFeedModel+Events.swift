import Foundation

/// Sự kiện của trình phát trang (`ShortFeedPlayerSlot.Event`) ⇒ trạng thái `ShortFeedModel`.
///
/// - Slot đã bị thay / gỡ (sự kiện về muộn) ⇒ bỏ.
/// - Hết video: feed item lặp lại; phim ngắn nhiều tập cuộn sang tập kế (`requestedScrollId`), tập cuối thì dừng.
/// - Lỗi phát: hết bộ giải mã (-11839) ⇒ hạ pool còn 2 rồi nạp lại một lần; còn phương án dự phòng ⇒ thử; hết ⇒ trang lỗi
///   (trang đang xem) hoặc về bìa (nạp lại khi tới lượt xem).
extension ShortFeedModel {
    func handle(_ event: ShortFeedPlayerSlot.Event, from slot: ShortFeedPlayerSlot) {
        let id = slot.entryId
        guard !isClosed, pool.slot(for: id) === slot else { return }
        switch event {
        case .ready:
            pageStates[id] = .player(isReady: true)
            applyStartSeconds(slot)
            if id == currentId { applyPlayback() }
        case .playingChanged:
            if id == currentId { updateActivityFlags() }
        case .playedToEnd:
            guard id == currentId else { return }
            handleEnded(slot)
        case .failed(let message, let isDecoderLimit):
            handleFailure(slot, message: message, isDecoderLimit: isDecoderLimit)
        case .tick(let seconds, let duration):
            guard id == currentId else { return }
            progress.update(seconds: seconds, duration: duration)
            if let entry = entry(id) {
                source.noteProgress(entry, seconds: seconds, duration: duration, isFinal: false)
            }
        }
    }

    private func applyStartSeconds(_ slot: ShortFeedPlayerSlot) {
        let id = slot.entryId
        guard !slot.hasStarted, !startSeekIds.contains(id), let entry = entry(id),
              let start = source.startSeconds(for: entry), start > 1 else { return }
        startSeekIds.insert(id)
        slot.seek(toSeconds: start)
    }

    private func handleEnded(_ slot: ShortFeedPlayerSlot) {
        let id = slot.entryId
        if let entry = entry(id) {
            source.noteProgress(entry, seconds: progress.duration, duration: progress.duration, isFinal: true)
        }
        switch source.endAction {
        case .loop:
            slot.rewind(thenPlay: true) { [weak self] in self?.shouldPlay(id) ?? false }
        case .advance:
            if let next = neighbor(of: id, offset: 1) {
                requestedScrollId = next
            } else {
                slot.rewind(thenPlay: false)
                isUserPaused = true
                applyPlayback()
            }
        }
    }

    private func handleFailure(_ slot: ShortFeedPlayerSlot, message: String, isDecoderLimit: Bool) {
        let id = slot.entryId
        if isDecoderLimit, pool.capacity > ShortFeedPlayerPool.reducedCapacity, let resolved = sources[id] {
            pool.reduceCapacity(reason: "Hết bộ giải mã video (-11839)", priority: priorityIds())
            pool.remove(id)
            syncPageStates(keep: nil)
            install(resolved, for: id)
            return
        }
        if var resolved = sources[id], resolved.advance() {
            AppLogger.shared.log("⚠️ [ShortFeed] Phát lỗi (\(message)) ⇒ thử phương án dự phòng: \(resolved.diagnostics)")
            pool.remove(id)
            install(resolved, for: id)
            return
        }
        AppLogger.shared.log("❌ [ShortFeed] Không phát được video: \(message)")
        pool.remove(id)
        sources[id] = nil
        resolver.forget(id)
        if id == currentId {
            pageStates[id] = .failed(message: "Không phát được video: \(message)", link: nil)
            updateActivityFlags()
        } else {
            pageStates[id] = .idle
        }
    }
}
