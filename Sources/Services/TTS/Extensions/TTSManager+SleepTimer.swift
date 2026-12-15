import Foundation

/// Hẹn giờ tắt TTS — chọn mốc, đếm chương, lưu / nạp, lúc hết giờ. Tách khỏi `TTSManager.swift` (file legacy chỉ được giảm
/// dòng); bộ đếm giây + `Timer` vẫn ở đó vì giữ thuộc tính lưu `sleepTimerObj`. Nhỏ dần trước khi dừng: `TTSManager+SleepFade`.
///
/// Bốn chế độ (`SleepTimerMode`):
/// - `minutes(N)`: chỉ đếm khi đang phát; tạm dừng giữ số giây; hết giờ ⇒ tạm dừng, chế độ giữ, lần phát sau đếm vòng mới.
/// - `endOfChapter` ("Hết chương"): hết chương đang nghe ⇒ tạm dừng; chế độ giữ.
/// - `chapters(total: N, remaining: R)` ("Hết N chương", N = 2 / 3 / 5 / 10 — 2026-12-15, anh Bửu duyệt plan mục 3):
///   **chương đang nghe dở là chương thứ nhất**; R = số chương còn phải nghe hết, tính cả chương đang nghe. Mỗi lần một
///   chương hết hẳn (đọc tới cuối, hoặc bấm "đoạn kế" ở đoạn cuối) R giảm 1; hết chương lúc R = 1 ⇒ tạm dừng, R về N (vòng
///   sau đủ N chương, như mốc phút). Nhảy chương tay (mục lục, nút chương trước / kế) và chương bị bỏ qua vì lỗi
///   (`skipFailedChapter`) **không** đếm. Chỉ lưu N ⇒ mở lại app là vòng mới.
extension TTSManager {
    /// Mốc "Hết N chương" của popup Hẹn giờ (`TTSSleepTimerPopup`). "Hết chương" (= 1) là ô riêng trong lưới mốc phút.
    static let sleepTimerChapterPresets = [2, 3, 5, 10]

    public var sleepTimerBadgeText: String {
        switch timerMode {
        case .off:
            return ""
        case .minutes:
            // Hiện cả khi bộ đếm đang tạm dừng: `pause()` giữ số giây còn lại, badge trống làm người
            // dùng tưởng hẹn giờ đã bị huỷ. Chỉ có `cancelSleepTimer` mới đưa số này về 0.
            guard sleepTimerRemainingSeconds > 0 else { return "" }
            let mins = sleepTimerRemainingSeconds / 60
            let secs = sleepTimerRemainingSeconds % 60
            return String(format: "%d:%02d", mins, secs)
        case .endOfChapter:
            return "Hết bài"
        case .chapters(_, let remaining):
            // Số chương còn phải nghe hết, tính cả chương đang nghe.
            return "\(remaining) chương"
        }
    }

    // MARK: - Người dùng chọn

    public func startSleepTimer(minutes: Int) {
        if minutes <= 0 {
            cancelSleepTimer()
            return
        }
        sleepTimerState.chapterStopMark = nil
        timerMode = .minutes(minutes)
        if isPlaying {
            startTimerCountdown(minutes: minutes)
        } else {
            stopTimerCountdown(keepMode: true)
            sleepTimerRemainingSeconds = minutes * 60
        }
        resetSleepFade(reason: "hẹn \(minutes) phút")
    }

    public func setStopAtEndOfChapter() {
        stopTimerCountdown(keepMode: false)
        sleepTimerState.chapterStopMark = nil
        timerMode = .endOfChapter
        resetSleepFade(reason: "hẹn hết chương")
        refreshSleepFade() // đang ở đoạn cuối chương ⇒ nhỏ dần ngay
    }

    /// "Hết N chương" — chương đang nghe dở tính là chương thứ nhất. `count` < 2 ⇒ như "Hết chương".
    public func setStopAfterChapters(_ count: Int) {
        guard count >= 2 else {
            setStopAtEndOfChapter()
            return
        }
        stopTimerCountdown(keepMode: false)
        sleepTimerState.chapterStopMark = nil
        timerMode = .chapters(total: count, remaining: count)
        AppLogger.shared.log("⏱️ [TTSSleepTimer] Hẹn dừng sau \(count) chương (tính cả chương \(playingChapterIndex) đang nghe)")
        resetSleepFade(reason: "hẹn \(count) chương")
    }

    public func cancelSleepTimer() {
        stopTimerCountdown(keepMode: false)
        timerMode = .off
        sleepTimerState.chapterStopMark = nil
        resetSleepFade(reason: "tắt hẹn giờ")
    }

    // MARK: - Lưu / nạp

    func persistSleepTimerMode() {
        let defaults = UserDefaults.standard
        switch timerMode {
        case .off:
            defaults.set("off", forKey: "ttsSleepTimerMode")
            defaults.removeObject(forKey: "ttsSleepTimerMinutes")
            defaults.removeObject(forKey: "ttsSleepTimerChapters")
        case .minutes(let mins):
            defaults.set("minutes", forKey: "ttsSleepTimerMode")
            defaults.set(mins, forKey: "ttsSleepTimerMinutes")
            defaults.removeObject(forKey: "ttsSleepTimerChapters")
        case .endOfChapter:
            defaults.set("endOfChapter", forKey: "ttsSleepTimerMode")
            defaults.removeObject(forKey: "ttsSleepTimerMinutes")
            defaults.removeObject(forKey: "ttsSleepTimerChapters")
        case .chapters(let total, _):
            defaults.set("chapters", forKey: "ttsSleepTimerMode")
            defaults.removeObject(forKey: "ttsSleepTimerMinutes")
            defaults.set(total, forKey: "ttsSleepTimerChapters")
        }
    }

    /// Chế độ đã lưu, đọc ở `init` (trước `super.init()` — hàm tĩnh, chỉ đọc `UserDefaults`).
    static func restoredSleepTimerMode() -> SleepTimerMode {
        let defaults = UserDefaults.standard
        switch defaults.string(forKey: "ttsSleepTimerMode") {
        case "minutes":
            let savedMins = defaults.integer(forKey: "ttsSleepTimerMinutes")
            return savedMins > 0 ? .minutes(savedMins) : .off
        case "endOfChapter":
            return .endOfChapter
        case "chapters":
            let total = defaults.integer(forKey: "ttsSleepTimerChapters")
            return total >= 2 ? .chapters(total: total, remaining: total) : .off
        default:
            return .off
        }
    }

    // MARK: - Hết giờ / hết chương

    /// Mốc phút đếm về 0 (nhịp đếm ở `scheduleSleepTimerTick`).
    func onSleepTimerExpired() {
        // Siri `pause()` giữ câu đang đọc để `continueSpeaking()` — câu đó tạo lúc đang nhỏ dần nên âm lượng gần 0 ⇒ phát
        // tiếp sẽ nghe thì thầm hết câu. Bỏ câu đó (như dừng cuối chương) để lần phát sau đọc lại đoạn ở âm lượng thường.
        if tool == "system", sleepTimerState.fadeGain < 1 {
            stopCurrentPlayback()
        }
        pause()
        // `pause()` giữ trình phát để phát tiếp ⇒ trả âm lượng ngay, không thì lần phát sau im.
        resetSleepFade(reason: "hết giờ")
        let label: String
        if case .minutes(let m) = timerMode {
            label = " (\(m) phút)"
        } else {
            label = ""
        }
        TTSPresentationEventCenter.shared.send(.showToast(message: "⏱️ Hẹn giờ\(label): Đã tự động tạm dừng đọc.", type: .info))
    }

    /// Chương đang đọc vừa hết hẳn (`nextParagraph` / `skipForward` ở chunk cuối, **trước** khi sang chương kế). `true` ⇒
    /// hẹn giờ theo chương dừng ở đây (đã tạm dừng + báo), bên gọi không sang chương kế.
    func stopsForSleepTimerAtChapterEnd() -> Bool {
        let chapterKey = "\(sessionID.uuidString)#\(playingChapterIndex)"
        if let mark = sleepTimerState.chapterStopMark {
            sleepTimerState.chapterStopMark = nil
            if mark == chapterKey {
                // Phát tiếp sau lần dừng: TTS đọc lại chunk cuối của chương vừa dừng rồi tới cuối chương lần nữa.
                AppLogger.shared.log("⏱️ [TTSSleepTimer] Chương \(playingChapterIndex) đã dừng ở lượt trước ⇒ không đếm lại, sang chương kế")
                return false
            }
        }
        switch timerMode {
        case .endOfChapter:
            stopForSleepTimer(chapterKey: chapterKey, message: "📖 Hẹn giờ: Đã tự động tạm dừng khi đọc hết chương.")
            return true
        case .chapters(let total, let remaining):
            guard remaining <= 1 else {
                timerMode = .chapters(total: total, remaining: remaining - 1)
                AppLogger.shared.log("⏱️ [TTSSleepTimer] Hết chương \(playingChapterIndex) ⇒ còn \(remaining - 1)/\(total) chương")
                return false
            }
            timerMode = .chapters(total: total, remaining: total) // vòng sau đủ N chương
            stopForSleepTimer(chapterKey: chapterKey, message: "📖 Hẹn giờ: Đã tự động tạm dừng sau \(total) chương.")
            return true
        case .off, .minutes:
            return false
        }
    }

    private func stopForSleepTimer(chapterKey: String, message: String) {
        AppLogger.shared.log("⏱️ [TTSSleepTimer] Hết chương \(playingChapterIndex) ⇒ tạm dừng")
        stopCurrentPlayback()
        pause()
        resetSleepFade(reason: "dừng cuối chương")
        sleepTimerState.chapterStopMark = chapterKey
        TTSPresentationEventCenter.shared.send(.showToast(message: message, type: .info))
    }
}
