import Foundation

/// Âm lượng phát của trình đọc offline (1.3.1294; 1.3.1393 chuẩn hoá RMS tiếng nói về mốc ext g.tts −17,8 dBFS ở 100 %) — nối `TTSPlaybackVolumeStage` vào hai trình phát của `TTSManager`. Ở file
/// riêng để `TTSManager.swift` (sát baseline dòng) chỉ đổi biểu thức tại chỗ đưa tiếng vào trình phát.
///
/// Mức đọc lại **mỗi lần** đưa một đoạn vào trình phát; đóng Cài đặt TTS mà mức đã đổi thì đoạn kế đã nạp sẵn trong hàng đợi
/// được nạp lại (`reloadPreparedNextAfterVolumeChange`) ⇒ mức mới nghe từ đoạn kế. Tiếng trong bộ đệm không bị nhân sẵn nên
/// không phải tổng hợp lại.
extension TTSManager {
    /// Hàng đợi offline (`NghiAudioPlayerQueue`): tiếng của trình đọc chính `tool` (vtts / NghiTTS / VieNeu).
    func offlineVolumeApplied(_ data: Data, chunk index: Int) -> Data {
        volumeApplied(data, tool: tool, chunk: index, role: "trình đọc")
    }

    /// Trình phát online: chỉ đoạn do giọng dự phòng đọc (`onlineFallbackEngine(forChunk:)`, như `remotePlaybackRate`) bị nhân
    /// theo mức của engine dự phòng; tiếng online giữ nguyên.
    func onlineFallbackVolumeApplied(_ data: Data, chunk index: Int) -> Data {
        guard let engine = onlineFallbackEngine(forChunk: index) else { return data }
        return volumeApplied(data, tool: engine.rawValue, chunk: index, role: "dự phòng")
    }

    /// Cài đặt TTS đóng mà mức Âm lượng của trình đọc chính đã đổi (`TTSSettingsPauseSession.finish`, sau
    /// `resumeAfterSettings`): đoạn kế đã nạp sẵn trong hàng đợi (nhân theo mức cũ) được nạp lại từ tiếng gốc còn trong
    /// `preloadedData` (bàn giao mới xoá) ⇒ mức mới nghe từ đoạn kế; đoạn đang đọc dở giữ mức cũ tới hết đoạn. Chỉ khi hàng đợi
    /// đang phát: lúc tạm dừng, bỏ đoạn kế (`discardNext`) làm hàng đợi quên trạng thái tạm dừng.
    func reloadPreparedNextAfterVolumeChange() {
        guard TTSManager.isLocalEngine(tool), isPlaying, nghiAudioPlayerQueue.isPlaying,
              let next = nghiAudioPlayerQueue.nextItem, preloadedData[next.paragraphIndex] != nil else { return }
        AppLogger.shared.log("🔊 [TTSVolume] Mức \(tool) đổi ⇒ nạp lại đoạn kế \(next.paragraphIndex) theo mức mới")
        nghiAudioPlayerQueue.clearPreparedNext()
        prepareNextNghiAudioIfPossible()
    }

    private func volumeApplied(_ data: Data, tool: String, chunk index: Int, role: String) -> Data {
        let factor = TTSOfflineVolumeSettings.factor(forTool: tool)
        let result = TTSPlaybackVolumeStage.apply(data, factor: factor)
        if result.applied, AppLogger.shared.isLoggingEnabled {
            let limit = result.limitDb < 0 ? String(format: " ghìm=%.1fdB", result.limitDb) : ""
            let measured = result.speechRMSDb.map { String(format: " rms=%.1fdB", $0) } ?? " rms=ngắn"
            AppLogger.shared.log(
                "🔊 [TTSVolume] Đoạn \(index) \(role) \(tool) ×\(String(format: "%.1f", factor))"
                    + "\(measured) bù=\(String(format: "%+.1f", result.normalizationGainDb))dB\(limit) "
                    + "mẫu=\(result.sampleCount) \(String(format: "%.1f", result.milliseconds))ms"
            )
        }
        return result.data
    }
}
