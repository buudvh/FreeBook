import Foundation

/// Nối trình đọc **VietTiny** vào `TTSManager`, cùng khuôn ViPocket (`TTSManager+ViPocket.swift`).
/// `TTSManager.swift` là file legacy chỉ được giảm dòng nên logic nằm ở đây.
///
/// VietTiny là engine **local** (`isLocalEngine`, đồng thời bị loại khỏi `isExtensionTool` — hai hàm
/// sửa cùng lúc ở `TTSManager+VieNeu.swift`), đi chung đường phát NghiTTS / VieNeu / vtts / ViPocket.
/// 24 giọng preset, `selectedVoice` là id giọng đã lưu (khoá `viettinyVoice`, id lạ về Trúc Ly).
/// Model không có tham số tốc độ gốc: WAV luôn 1,0×, trình phát kéo theo thanh Tốc độ (khuôn
/// DongLao). Dùng chung ngưỡng đệm NghiTTS, chunk mặc định 500 như vtts/ViPocket.
extension TTSManager {
    enum VietTinySettings {
        static let tool = VietTinyModelStore.tool
        static let voiceKey = "viettinyVoice"
        static let rateKey = "viettinyRate"
        /// Engine không chỉnh cao độ; vẫn lưu riêng để không lọt vào `extPitch_viettiny`.
        static let pitchKey = "viettinyPitch"
        static let chunkKey = "viettinyChunk"
        static let defaultChunkLength = 500
    }

    /// Nạp tham số riêng của VietTiny khi Picker đổi sang VietTiny (và lúc mở app qua
    /// `loadParamsForCurrentTool()`). Mặc định trùng `resetPrefetchSettings()`.
    func applyVietTinyParamsIfNeeded() {
        guard tool == VietTinySettings.tool else { return }
        let defaults = UserDefaults.standard

        let defaultRate = defaults.object(forKey: "ttsRate") != nil
            ? defaults.double(forKey: "ttsRate") : 1.0
        let savedRate = defaults.double(forKey: VietTinySettings.rateKey)
        self.speed = savedRate > 0 ? savedRate : defaultRate

        let defaultPitch = defaults.object(forKey: "ttsPitch") != nil
            ? defaults.double(forKey: "ttsPitch") : 1.0
        let savedPitch = defaults.double(forKey: VietTinySettings.pitchKey)
        self.pitch = savedPitch > 0 ? savedPitch : defaultPitch

        self.selectedVoice = VietTinyModelStore.storedVoice.id

        let savedChunk = defaults.object(forKey: VietTinySettings.chunkKey) != nil
            ? defaults.integer(forKey: VietTinySettings.chunkKey)
            : VietTinySettings.defaultChunkLength
        self.chunkLength = savedChunk > 0 ? savedChunk : VietTinySettings.defaultChunkLength
        self.prefetchDelayMs = 500

        AppLogger.shared.log("[TTSRoute] nap tham so VietTiny voice=\(self.selectedVoice) rate=\(self.speed) chunk=\(self.chunkLength) installed=\(VietTinyModelStore.isInstalled)")
    }

    /// Chọn giọng VietTiny ở sheet Giọng đọc (khuôn `selectViPocketVoice`): trình đọc đang là
    /// VietTiny thì gán `selectedVoice` (persist + bỏ đệm qua didSet) và nạp sẵn; trình đọc
    /// khác (màn Giọng dự phòng) chỉ ghi khoá giọng đã lưu, không đụng `selectedVoice` của nó.
    func selectVietTinyVoice(_ voice: VietTinyModelStore.Voice) {
        AppLogger.shared.log("[TTSRoute] chon giong viettiny \(voice.id) (trinh doc=\(tool))")
        guard tool == VietTinySettings.tool else {
            UserDefaults.standard.set(voice.id, forKey: VietTinySettings.voiceKey)
            return
        }
        guard selectedVoice != voice.id else { return }
        selectedVoice = voice.id
        scheduleNghiWarmUp()
    }

    /// Nhả runtime VietTiny khi không ai cần nữa: trình đọc không phải VietTiny và VietTiny không
    /// phải giọng dự phòng của trình đọc online (khuôn `releaseVttsRuntimeIfUnused`).
    func releaseVietTinyRuntimeIfUnused(reason: String) {
        guard tool != VietTinySettings.tool else { return }
        if TTSOnlineFallbackSettings.isOnlineTool(tool),
           TTSOnlineFallbackSettings.engine == .viettiny {
            AppLogger.shared.log("🗣️ [VietTiny] \(reason) — giữ runtime vì VietTiny là giọng dự phòng")
            return
        }
        AppLogger.shared.log("🗣️ [VietTiny] \(reason) — trình đọc không dùng VietTiny, nhả runtime")
        VietTinyTTSService.shared.releaseRuntime()
    }
}
