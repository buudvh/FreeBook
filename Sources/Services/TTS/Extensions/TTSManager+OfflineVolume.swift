import Foundation

/// Âm lượng phát của trình đọc offline (1.3.1285) — nối `TTSPlaybackVolumeStage` vào hai trình phát của `TTSManager`. Ở file
/// riêng để `TTSManager.swift` (sát baseline dòng) chỉ đổi biểu thức tại chỗ đưa tiếng vào trình phát.
///
/// Mức đọc lại **mỗi lần** đưa một đoạn vào trình phát ⇒ kéo thanh lúc đang nghe thì áp từ đoạn được nạp vào trình phát sau
/// đó (đoạn kế đã nạp sẵn trong hàng đợi offline giữ mức cũ). Tiếng trong bộ đệm không bị nhân sẵn nên không phải tổng hợp lại.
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

    private func volumeApplied(_ data: Data, tool: String, chunk index: Int, role: String) -> Data {
        let factor = TTSOfflineVolumeSettings.factor(forTool: tool)
        let result = TTSPlaybackVolumeStage.apply(data, factor: factor)
        if result.applied, AppLogger.shared.isLoggingEnabled {
            let limit = result.limitDb < 0 ? String(format: " ghìm=%.1fdB", result.limitDb) : ""
            AppLogger.shared.log(
                "🔊 [TTSVolume] Đoạn \(index) \(role) \(tool) ×\(String(format: "%.1f", factor))\(limit) "
                    + "mẫu=\(result.sampleCount) \(String(format: "%.1f", result.milliseconds))ms"
            )
        }
        return result.data
    }
}
