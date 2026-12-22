import Foundation

/// Nối trình đọc **ViPocket** vào `TTSManager`, cùng khuôn vtts (`TTSManager+Vtts.swift`).
/// `TTSManager.swift` là file legacy chỉ được giảm dòng nên logic nằm ở đây; file legacy chỉ thêm
/// `tool == ViPocketSettings.tool` vào nhánh `loadParamsForCurrentTool()` sẵn có.
///
/// ViPocket là engine **local** (`isLocalEngine`, đồng thời bị loại khỏi `isExtensionTool` — hai hàm
/// sửa cùng lúc ở `TTSManager+VieNeu.swift`), đi chung đường phát NghiTTS / VieNeu / vtts. Hai giọng
/// v2, `selectedVoice` là id giọng đã lưu (khoá `vipocketVoice`, id v1 hợp lệ hoá về Ngọc Huyền).
/// **Tự đọc nhanh** theo thanh Tốc độ kẹp 1,0–2,0× (`length_scale`), trình phát chỉ kéo phần vượt —
/// khuôn vtts. RTF ~0,10 ⇒ dùng chung ngưỡng đệm NghiTTS, chunk mặc định 500 như vtts.
extension TTSManager {
    enum ViPocketSettings {
        static let tool = ViPocketModelStore.tool
        static let voiceKey = "vipocketVoice"
        static let rateKey = "vipocketRate"
        /// Engine không chỉnh cao độ; vẫn lưu riêng để không lọt vào `extPitch_vipocket`.
        static let pitchKey = "vipocketPitch"
        static let chunkKey = "vipocketChunk"
        static let defaultChunkLength = 500
    }

    /// Tốc độ ViPocket tự tạo tiếng theo tốc độ nghe đã lưu (khoá `vipocketRate`, chưa có ⇒
    /// `ttsRate` ⇒ 1). Một giá trị cho trình đọc chính lẫn giọng dự phòng.
    nonisolated static var viPocketSynthesisSpeed: Double {
        let defaults = UserDefaults.standard
        let saved = defaults.double(forKey: ViPocketSettings.rateKey)
        let listening = saved > 0 ? saved
            : (defaults.double(forKey: "ttsRate") > 0 ? defaults.double(forKey: "ttsRate") : 1)
        return ViPocketTTSService.clampedNativeSpeed(listening)
    }

    /// Nạp tham số riêng của ViPocket khi Picker đổi sang ViPocket (và lúc mở app qua
    /// `loadParamsForCurrentTool()`). Mặc định trùng `resetPrefetchSettings()`.
    func applyViPocketParamsIfNeeded() {
        guard tool == ViPocketSettings.tool else { return }
        let defaults = UserDefaults.standard

        let defaultRate = defaults.object(forKey: "ttsRate") != nil
            ? defaults.double(forKey: "ttsRate") : 1.0
        let savedRate = defaults.double(forKey: ViPocketSettings.rateKey)
        self.speed = savedRate > 0 ? savedRate : defaultRate

        let defaultPitch = defaults.object(forKey: "ttsPitch") != nil
            ? defaults.double(forKey: "ttsPitch") : 1.0
        let savedPitch = defaults.double(forKey: ViPocketSettings.pitchKey)
        self.pitch = savedPitch > 0 ? savedPitch : defaultPitch

        self.selectedVoice = ViPocketModelStore.storedVoice.id

        let savedChunk = defaults.object(forKey: ViPocketSettings.chunkKey) != nil
            ? defaults.integer(forKey: ViPocketSettings.chunkKey)
            : ViPocketSettings.defaultChunkLength
        self.chunkLength = savedChunk > 0 ? savedChunk : ViPocketSettings.defaultChunkLength
        self.prefetchDelayMs = 500

        AppLogger.shared.log("[TTSRoute] nap tham so ViPocket voice=\(self.selectedVoice) rate=\(self.speed) chunk=\(self.chunkLength) installed=\(ViPocketModelStore.isInstalled)")
    }

    /// Chọn giọng ViPocket ở sheet Giọng đọc (khuôn `selectDongLaoVoice`): trình đọc đang là
    /// ViPocket thì gán `selectedVoice` (persist + bỏ đệm qua didSet) và nạp sẵn; trình đọc
    /// khác (màn Giọng dự phòng) chỉ ghi khoá giọng đã lưu, không đụng `selectedVoice` của nó.
    func selectViPocketVoice(_ voice: ViPocketModelStore.Voice) {
        AppLogger.shared.log("[TTSRoute] chon giong vipocket \(voice.id) (trinh doc=\(tool))")
        guard tool == ViPocketSettings.tool else {
            UserDefaults.standard.set(voice.id, forKey: ViPocketSettings.voiceKey)
            return
        }
        guard selectedVoice != voice.id else { return }
        selectedVoice = voice.id
        scheduleNghiWarmUp()
    }

    /// Nhả runtime ViPocket khi không ai cần nữa: trình đọc không phải ViPocket và ViPocket không
    /// phải giọng dự phòng của trình đọc online (khuôn `releaseVttsRuntimeIfUnused`).
    func releaseViPocketRuntimeIfUnused(reason: String) {
        guard tool != ViPocketSettings.tool else { return }
        if TTSOnlineFallbackSettings.isOnlineTool(tool),
           TTSOnlineFallbackSettings.engine == .vipocket {
            AppLogger.shared.log("🗣️ [ViPocket] \(reason) — giữ runtime vì ViPocket là giọng dự phòng")
            return
        }
        AppLogger.shared.log("🗣️ [ViPocket] \(reason) — trình đọc không dùng ViPocket, nhả runtime")
        ViPocketTTSService.shared.releaseRuntime()
    }
}
