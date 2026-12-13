import Foundation

/// Phần tổng hợp âm thanh của bộ đệm prefix chương kế tiếp, tách khỏi
/// [`TTSNextChapterPrefixCache`](TTSNextChapterPrefixCache.swift) để file đó không vượt trần 400 dòng.
///
/// Toàn bộ là `static` + `nonisolated`: nhận đủ tham số, không đọc trạng thái nào của cache, nên chạy
/// được ngoài `MainActor` và không có đường nào để hai bên lệch trạng thái.
enum TTSNextChapterPrefixSynthesizer {

    /// Một chunk, một lượt tổng hợp — engine local hoặc TTS tiện ích.
    static func one(
        key: TTSPreparedNextChapterKey,
        textToSpeak: String,
        boundaryKind: TTSBoundaryKind,
        synthesisKey: String,
        offset: Int,
        prefetchDelayMs: Int,
        localService: (any LocalTTSEngine)?,
        extService: ExtTTSService,
        audioWorker: TTSAudioSynthesisWorker
    ) async throws -> Data {
        if TTSManager.isLocalEngine(key.tool) {
            guard let localService else { throw CancellationError() }
            return try await localService.synthesize(
                text: textToSpeak,
                voice: key.selectedVoice,
                // VieNeu tổng hợp ở **tốc độ tổng hợp** đã cài đặt; các engine local khác giữ 1,0.
                speed: TTSManager.localSynthesisSpeed(forTool: key.tool),
                boundaryKind: boundaryKind,
                priority: .optionalReserve,
                requestID: UUID(),
                synthesisKey: synthesisKey
            )
        }

        return try await audioWorker.synthesizeParagraph(
            synthesisKey: synthesisKey,
            engine: key.tool,
            textLength: textToSpeak.count,
            priority: .nextChapter,
            offset: offset,
            prefetchDelayMs: prefetchDelayMs
        ) {
            try await extService.synthesizeData(
                tool: key.tool,
                text: textToSpeak,
                voice: key.selectedVoice,
                localPath: key.extensionLocalPath,
                configJson: key.extensionConfigJson
            )
        }
    }
}
