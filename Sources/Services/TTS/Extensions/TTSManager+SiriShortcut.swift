import Foundation

/// Trình đọc **"Siri giọng hay (Phím tắt)"** (`SiriShortcutTTSSettings.tool`, 2026-12-13) trong `TTSManager`.
///
/// Đi **đường remote** (`speakCurrent` ⇒ `playExtensionTTS`, nạp trước `startPrefetchTask`, chương kế, giọng dự phòng) —
/// tổng hợp rẽ ở `ExtTTSService.synthesizeData(tool:…)`. Không phải TTS tiện ích (`isExtensionTool` loại nó): không có gói,
/// cấu hình JS, `packageId`. Tham số riêng: tốc độ (`siriShortcutRate`), độ dài đoạn (`siriShortcutChunk`); cao độ không có,
/// giọng chọn trong phím tắt, số đoạn nạp trước cố định.
extension TTSManager {
    /// Nhánh `tool == SiriShortcutTTSSettings.tool` của `loadParamsForCurrentTool()` (cả lúc mở app). Mặc định phải **trùng**
    /// `resetPrefetchSettings()`.
    func applySiriShortcutParamsIfNeeded() {
        guard tool == SiriShortcutTTSSettings.tool else { return }
        let defaults = UserDefaults.standard
        let defaultRate = defaults.object(forKey: "ttsRate") != nil ? defaults.double(forKey: "ttsRate") : 1.0
        let savedRate = defaults.double(forKey: SiriShortcutTTSSettings.rateKey)
        speed = savedRate > 0 ? savedRate : defaultRate
        pitch = 1.0
        selectedVoice = SiriShortcutTTSSettings.voiceId
        extPrefetchCount = SiriShortcutTTSSettings.prefetchCount
        let savedChunk = defaults.integer(forKey: SiriShortcutTTSSettings.chunkKey)
        chunkLength = savedChunk > 0 ? savedChunk : SiriShortcutTTSSettings.defaultChunkLength
        prefetchDelayMs = SiriShortcutTTSSettings.prefetchDelayMs
        AppLogger.shared.log("[TTSRoute] nap tham so Siri phim tat rate=\(speed) chunk=\(chunkLength) cong=\(SiriShortcutTTSSettings.port)")
    }

    /// Bật máy chủ `127.0.0.1` khi trình đọc là "Siri giọng hay", tắt khi đổi sang trình đọc khác. Gọi đầu
    /// `loadParamsForCurrentTool()` (mở app + mỗi lần đổi trình đọc); gọi lại vô hại.
    func syncSiriShortcutServer() {
        SiriShortcutHTTPServer.shared.setEnabled(tool == SiriShortcutTTSSettings.tool)
    }

    /// Máy mất mạng **và** trình đọc cần mạng. Phím tắt chạy trên máy qua `127.0.0.1` ⇒ mất mạng không làm nó hỏng, đừng
    /// bật giọng dự phòng vì mạng (Siri giọng hay có thể cần mạng tải giọng — nếu vậy phím tắt sẽ tự báo lỗi / hết giờ).
    var remoteEngineIsOffline: Bool {
        tool != SiriShortcutTTSSettings.tool && !TTSNetworkReachability.shared.isSatisfied
    }
}
