import Foundation

/// **Giọng riêng cho từng truyện** (2026-12-15, plan mục 16 — anh Bửu chọn công tắc "Giọng riêng cho truyện này" ở Cài đặt
/// TTS, hiện khi đang nghe một truyện). Lưu + cách tạm ghi đè khoá chung: `TTSBookVoiceStore`.
///
/// - Bật: lấy trình đọc + giọng + tốc độ đang dùng làm bản riêng của truyện, bắt đầu áp (khoá chung lúc đó **là** giá trị
///   chung ⇒ được sao làm bản dự phòng). Từ đó mọi lần đổi trình đọc / giọng / tốc độ khi đang nghe truyện này chỉ nằm ở bản
///   riêng: rời truyện thì chép vào bản riêng rồi trả khoá chung.
/// - Nghe truyện (`startSpeaking`): truyện có bản riêng ⇒ áp; truyện khác không có ⇒ trả cài đặt chung. Cùng truyện ⇒ không
///   làm gì. TTS tiện ích trong bản riêng đã gỡ ⇒ dùng cài đặt chung (log).
/// - Dừng hẳn (`stopPlayback(keepWidget: false)`) ⇒ trả cài đặt chung sau 1,5 s nếu chưa nghe lại; tạm dừng thì vẫn áp.
/// - Tắt: xoá bản riêng, trả cài đặt chung (đóng Cài đặt TTS ⇒ `TTSSettingsSnapshot` khác ⇒ dựng lại đoạn như mọi lần đổi
///   trình đọc).
/// - Đổi nguồn lúc đang nghe (`handOffSession`) ⇒ dấu đang áp sang truyện mới, truyện mới chưa có bản riêng thì nhận giá trị
///   đang dùng.
extension TTSManager {
    func isBookVoiceEnabled(bookId: String) -> Bool {
        TTSBookVoiceStore.shared.hasProfile(bookId: bookId)
    }

    /// Công tắc ở Cài đặt TTS (`TTSBookVoiceToggleRow`).
    func setBookVoiceEnabled(_ isOn: Bool, bookId: String) {
        guard !bookId.isEmpty else { return }
        let store = TTSBookVoiceStore.shared
        if isOn {
            let live = TTSBookVoiceStore.liveProfile()
            if let applied = store.appliedBookId, applied != bookId {
                // Không xảy ra theo luồng thường (dấu đang áp luôn là truyện đang nghe) — vẫn giữ đúng bất biến.
                store.endOverride()
                store.beginOverride(bookId: bookId, tool: live.tool)
                TTSBookVoiceStore.writeGlobal(live)
            } else {
                store.beginOverride(bookId: bookId, tool: live.tool) // đã áp truyện này ⇒ chỉ giữ dấu
            }
            store.setProfile(live, bookId: bookId)
            AppLogger.shared.log("🎙️ [TTSBookVoice] Bật giọng riêng bookId=\(bookId) tool=\(live.tool) voice=\(live.voice) speed=\(live.speed)")
        } else {
            store.remove(bookId: bookId)
            AppLogger.shared.log("🎙️ [TTSBookVoice] Tắt giọng riêng bookId=\(bookId) ⇒ về cài đặt chung")
            if store.appliedBookId == bookId {
                store.endOverride()
                reloadReaderParamsFromDefaults()
            }
        }
    }

    /// Đầu `startSpeaking` (sau `stopCurrentPlayback`, trước khi đọc `chunkLength` / cấu hình phiên âm thanh).
    func applyBookVoiceScope(for bookId: String) {
        let store = TTSBookVoiceStore.shared
        let applied = store.appliedBookId
        guard applied != bookId else { return }
        var needsReload = false
        if let applied {
            store.endOverride()
            needsReload = true
            AppLogger.shared.log("🎙️ [TTSBookVoice] Rời giọng riêng của bookId=\(applied) (nghe truyện khác)")
        }
        if let profile = store.profile(bookId: bookId) {
            if TTSManager.isExtensionTool(profile.tool), TTSManager.libraryExtensionLocalPath(tool: profile.tool).isEmpty {
                AppLogger.shared.log("❌ [TTSBookVoice] Giọng riêng của bookId=\(bookId) dùng TTS tiện ích \(profile.tool) đã gỡ ⇒ dùng cài đặt chung")
            } else {
                store.beginOverride(bookId: bookId, tool: profile.tool)
                TTSBookVoiceStore.writeGlobal(profile)
                needsReload = true
                AppLogger.shared.log("🎙️ [TTSBookVoice] Áp giọng riêng bookId=\(bookId) tool=\(profile.tool) voice=\(profile.voice) speed=\(profile.speed)")
            }
        }
        if needsReload { reloadReaderParamsFromDefaults() }
    }

    /// `stopPlayback(keepWidget: false)`: trả cài đặt chung sau 1,5 s nếu vẫn không có phiên. Nút tai nghe Reader dừng rồi
    /// đọc lại cùng truyện ngay (`restartTTS`) ⇒ khỏi trả rồi áp lại (đổi trình đọc hai lần, nhả rồi nạp lại runtime vtts).
    func scheduleBookVoiceLeaveAfterStop() {
        guard TTSBookVoiceStore.shared.appliedBookId != nil else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard let self, self.playingBookId.isEmpty else { return }
            self.leaveBookVoiceScope(reason: "dừng hẳn")
        }
    }

    func leaveBookVoiceScope(reason: String) {
        guard let bookId = TTSBookVoiceStore.shared.endOverride() else { return }
        AppLogger.shared.log("🎙️ [TTSBookVoice] Rời giọng riêng của bookId=\(bookId) (\(reason)) ⇒ về cài đặt chung")
        // Không phát gì (có khi ở nền) ⇒ không nạp sẵn model offline (Nano ~63 MB, Turbo ~188 MB); lần bấm nghe sau tự nạp.
        reloadReaderParamsFromDefaults(warmsUpEngine: false)
    }

    /// `handOffSession` (đổi nguồn lúc đang nghe), **trước** khi `playingBookId` đổi.
    func moveBookVoiceScope(from oldBookId: String, to newBookId: String) {
        let store = TTSBookVoiceStore.shared
        guard oldBookId != newBookId, store.appliedBookId == oldBookId else { return }
        if !store.hasProfile(bookId: newBookId), store.hasProfile(bookId: oldBookId) {
            store.setProfile(TTSBookVoiceStore.liveProfile(), bookId: newBookId)
        }
        store.moveOverride(to: newBookId)
        AppLogger.shared.log("🎙️ [TTSBookVoice] Đổi nguồn ⇒ giọng riêng chuyển bookId=\(oldBookId) → \(newBookId)")
    }

    /// `noteReaderToolChanged` (từ `tool.didSet`, trước khi nạp tham số trình đọc mới): đang áp ⇒ sao thêm khoá của nó.
    func noteBookVoiceToolChanged() {
        TTSBookVoiceStore.shared.backUpKeysIfNeeded(forTool: tool)
    }

    /// Khoá chung vừa đổi (áp / trả) ⇒ nạp lại trình đọc + giọng + tốc độ vào bộ nhớ. Trình đọc đổi ⇒ như đổi ở menu "Trình
    /// đọc" (`tool.didSet` + đường dẫn / cấu hình tiện ích như `TTSSettingsView`); không đổi ⇒ nạp lại tham số, giọng engine
    /// offline đổi (VieNeu có thể đổi Nano ↔ Turbo) ⇒ nạp sẵn engine như `selectVieNeuVoice`. `warmsUpEngine == false` (rời
    /// truyện vì dừng hẳn) ⇒ huỷ lượt nạp sẵn mà `tool.didSet` vừa hẹn (debounce 500 ms) và không hẹn thêm.
    private func reloadReaderParamsFromDefaults(warmsUpEngine: Bool = true) {
        let defaults = UserDefaults.standard
        let storedTool = defaults.string(forKey: "ttsTool").flatMap { $0.isEmpty ? nil : $0 } ?? VttsSettings.tool
        if storedTool != tool {
            tool = storedTool
            let path = TTSManager.libraryExtensionLocalPath(tool: storedTool)
            let config = TTSManager.isExtensionTool(storedTool)
                ? (TTSManager.libraryExtensionConfigJson(tool: storedTool) ?? defaults.string(forKey: "ttsExtensionConfigJson") ?? "{}")
                : "{}"
            if extensionLocalPath != path { extensionLocalPath = path }
            if extensionConfigJson != config {
                extensionConfigJson = config // `didSet` nạp lại tham số tiện ích với đường dẫn mới
            } else if TTSManager.isExtensionTool(storedTool) {
                loadParamsForCurrentTool() // `tool.didSet` vừa nạp với đường dẫn cũ
            }
            if !warmsUpEngine {
                nghiWarmUpTask?.cancel()
                nghiWarmUpTask = nil
            }
        } else {
            let voiceBefore = selectedVoice
            loadParamsForCurrentTool()
            if warmsUpEngine, selectedVoice != voiceBefore, TTSManager.isLocalEngine(tool) {
                scheduleNghiWarmUp()
            }
        }
        AppLogger.shared.log("🎙️ [TTSBookVoice] Nạp lại trình đọc tool=\(tool) voice=\(selectedVoice) speed=\(speed)")
    }
}
