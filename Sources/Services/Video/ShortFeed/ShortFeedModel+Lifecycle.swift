import AVFoundation
import UIKit

/// Vòng đời của `ShortFeedModel`: những thứ **chặn** phát mà không đổi ý muốn của người dùng (`isUserPaused`).
///
/// - Rời app / khoá màn (`willResignActive`) ⇒ dừng; quay lại (`didBecomeActive`) ⇒ chỉ phát tiếp nếu trước đó đang phát
///   (anh Bửu chốt 16/12). Feed không phát nền, không màn khoá, không PiP.
/// - Màn khác che feed (ⓘ mở màn xem phim) ⇒ `coverBegan()` / `coverEnded()`; gọi lặp an toàn.
/// - Ngắt âm thanh (cuộc gọi, báo thức) ⇒ dừng; hết ngắt mà hệ thống không báo "nên phát tiếp" ⇒ coi như người dùng
///   dừng (chạm để phát). Ngắt `appWasSuspended` bỏ qua; quay lại app hoặc người dùng chạm phát ⇒ bỏ chặn ngắt (iOS
///   không hứa luôn gửi `.ended`).
/// - Cảnh báo bộ nhớ ⇒ pool hạ còn 2 trình phát.
extension ShortFeedModel {
    func installLifecycleObservers() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        let resign = center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.addBlocker(.background) }
        }
        let active = center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.handleBecameActive() }
        }
        let memory = center.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.handleMemoryWarning() }
        }
        let interruption = center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] note in
            // Đọc userInfo trước khi vào main actor (`Notification` không mang qua ranh giới isolation).
            let typeRaw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsRaw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
            let reasonRaw = note.userInfo?[AVAudioSessionInterruptionReasonKey] as? UInt
            MainActor.assumeIsolated {
                self?.handleInterruption(typeRaw: typeRaw, optionsRaw: optionsRaw, reasonRaw: reasonRaw)
            }
        }
        observers = [resign, active, memory, interruption]
        if UIApplication.shared.applicationState != .active {
            blockers.insert(.background)
        }
    }

    func removeLifecycleObservers() {
        for token in observers {
            NotificationCenter.default.removeObserver(token)
        }
        observers = []
    }

    // MARK: - Bị che

    /// Màn khác (màn xem phim của ⓘ) sắp che feed ⇒ dừng, không đổi ý muốn phát.
    func coverBegan() {
        addBlocker(.covered)
    }

    /// Màn che đã đóng ⇒ phát tiếp nếu trước đó đang phát (giành lại phiên âm thanh — màn xem phim vừa dùng nó).
    func coverEnded() {
        removeBlocker(.covered)
    }

    // MARK: - Chặn phát

    func addBlocker(_ blocker: Blocker) {
        guard !isClosed, blockers.insert(blocker).inserted else { return }
        AppLogger.shared.log("⏸️ [ShortFeed] Chặn phát: \(blocker)")
        applyPlayback()
    }

    func removeBlocker(_ blocker: Blocker) {
        guard !isClosed, blockers.remove(blocker) != nil else { return }
        AppLogger.shared.log("▶️ [ShortFeed] Hết chặn phát: \(blocker) (còn \(blockers.count))")
        applyPlayback()
    }

    /// Quay lại app: bỏ chặn "ra nền", và cả chặn "ngắt âm thanh" — iOS không hứa luôn gửi `.ended` (vd cuộc gọi kết
    /// thúc lúc app đang ở nền), giữ lại thì feed không bao giờ phát nữa.
    private func handleBecameActive() {
        guard !isClosed else { return }
        if blockers.remove(.interruption) != nil {
            AppLogger.shared.log("▶️ [ShortFeed] Quay lại app ⇒ bỏ chặn ngắt âm thanh chưa có lượt kết thúc")
        }
        removeBlocker(.background)
    }

    private func handleInterruption(typeRaw: UInt?, optionsRaw: UInt?, reasonRaw: UInt?) {
        guard let typeRaw, let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else { return }
        switch type {
        case .began:
            // App bị treo khi phiên còn bật ⇒ lúc chạy lại iOS gửi `.began` lý do `appWasSuspended` mà không có `.ended`.
            if let reasonRaw, AVAudioSession.InterruptionReason(rawValue: reasonRaw) == .appWasSuspended {
                AppLogger.shared.log("🔊 [ShortFeed] Bỏ qua ngắt âm thanh do app bị treo (appWasSuspended)")
                return
            }
            addBlocker(.interruption)
        case .ended:
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw ?? 0)
            if !options.contains(.shouldResume), blockers.contains(.interruption) {
                isUserPaused = true
            }
            removeBlocker(.interruption)
        @unknown default:
            break
        }
    }

    private func handleMemoryWarning() {
        guard !isClosed else { return }
        pool.reduceCapacity(reason: "Cảnh báo bộ nhớ", priority: priorityIds())
        syncPageStates(keep: nil)
    }
}
