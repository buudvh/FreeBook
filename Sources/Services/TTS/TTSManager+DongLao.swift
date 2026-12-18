import Foundation

/// Nối trình đọc **DongLao** vào `TTSManager`, cùng khuôn ViPocket
/// (`TTSManager+ViPocket.swift`). `TTSManager.swift` là file legacy chỉ được giảm dòng
/// nên logic nằm ở đây; phần wiring chỉ thêm nhánh vào các chỗ dùng chung (xem báo cáo
/// bàn giao: `isLocalEngine`/`isExtensionTool`, `localEngine`, `loadParamsForCurrentTool`,
/// persist/reset, profile `.dongLao`, giọng dự phòng, snapshot/backup).
///
/// DongLao là engine **local**, đi chung đường phát NghiTTS / VieNeu / vtts / ViPocket.
/// 40 giọng preset, `selectedVoice` là id trong `DongLaoVoiceCatalog` (mặc định
/// `lan-anh`). **Không tự đọc nhanh**: model không có `length_scale`, WAV luôn 1,0× và
/// trình phát kéo theo `speed` (`localPlaybackRate` nhánh mặc định) ⇒
/// `localSynthesisSpeed(forTool:)` giữ nguyên 1,0 cho tool này, không cần thêm nhánh.
extension TTSManager {
    enum DongLaoSettings {
        static let tool = DongLaoModelStore.tool
        static let voiceKey = "donglaoVoice"
        static let rateKey = "donglaoRate"
        /// Engine không chỉnh cao độ; vẫn lưu riêng để không lọt vào `extPitch_donglao`.
        static let pitchKey = "donglaoPitch"
        static let chunkKey = "donglaoChunk"
        static let defaultChunkLength = 500
    }

    /// Giọng DongLao đã lưu, hợp lệ hoá về catalog (chưa lưu / id lạ ⇒ `lan-anh`).
    /// `nonisolated` vì đọc `UserDefaults` thuần — giọng dự phòng / prefetch gọi ngoài main.
    nonisolated static var dongLaoVoiceID: String {
        DongLaoVoiceCatalog.resolvedVoiceID(
            UserDefaults.standard.string(forKey: DongLaoSettings.voiceKey) ?? ""
        )
    }

    /// Nạp tham số riêng của DongLao khi Picker đổi sang DongLao (và lúc mở app qua
    /// `loadParamsForCurrentTool()`). Mặc định trùng `resetPrefetchSettings()` của wiring.
    func applyDongLaoParamsIfNeeded() {
        guard tool == DongLaoSettings.tool else { return }
        let defaults = UserDefaults.standard

        let defaultRate = defaults.object(forKey: "ttsRate") != nil
            ? defaults.double(forKey: "ttsRate") : 1.0
        let savedRate = defaults.double(forKey: DongLaoSettings.rateKey)
        self.speed = savedRate > 0 ? savedRate : defaultRate

        let defaultPitch = defaults.object(forKey: "ttsPitch") != nil
            ? defaults.double(forKey: "ttsPitch") : 1.0
        let savedPitch = defaults.double(forKey: DongLaoSettings.pitchKey)
        self.pitch = savedPitch > 0 ? savedPitch : defaultPitch

        self.selectedVoice = Self.dongLaoVoiceID

        let savedChunk = defaults.object(forKey: DongLaoSettings.chunkKey) != nil
            ? defaults.integer(forKey: DongLaoSettings.chunkKey)
            : DongLaoSettings.defaultChunkLength
        self.chunkLength = savedChunk > 0 ? savedChunk : DongLaoSettings.defaultChunkLength
        self.prefetchDelayMs = 500

        AppLogger.shared.log("[TTSRoute] nap tham so DongLao voice=\(self.selectedVoice) rate=\(self.speed) chunk=\(self.chunkLength) installed=\(DongLaoModelStore.isInstalled)")
    }

    /// Nhả runtime DongLao khi không ai cần nữa: trình đọc không phải DongLao và DongLao
    /// không phải giọng dự phòng của trình đọc online (khuôn `releaseViPocketRuntimeIfUnused`).
    ///
    /// So chuỗi thô `ttsOnlineFallbackTool` thay vì `TTSOnlineFallbackSettings.Engine.donglao`
    /// để file này biên dịch được trước khi wiring thêm case đó; wiring xong vẫn đúng.
    func releaseDongLaoRuntimeIfUnused(reason: String) {
        guard tool != DongLaoSettings.tool else { return }
        if TTSOnlineFallbackSettings.isOnlineTool(tool),
           UserDefaults.standard.string(forKey: TTSOnlineFallbackSettings.toolKey)
               == DongLaoSettings.tool {
            AppLogger.shared.log("🗣️ [DongLao] \(reason) — giữ runtime vì DongLao là giọng dự phòng")
            return
        }
        AppLogger.shared.log("🗣️ [DongLao] \(reason) — trình đọc không dùng DongLao, nhả runtime")
        DongLaoTTSService.shared.releaseRuntime()
    }
}
