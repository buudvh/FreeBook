import Foundation

/// Bước **tạo giọng Nano** từ một file mẫu — dùng chung cho sheet nhân bản (`VieNeuVoiceCloneFlow+Save`) và "Tạo bản Nano"
/// (`VieNeuVoiceCopyRunner`, 1.3.937). `enrollVoice` cắt lặng + khử nhiễu như upstream (1.3.1392, mặc định bật)
/// → lưu vào kho Nano kèm **đoạn mẫu đã tiền xử lý** (WAV tạm) → nạp lại catalog của engine (engine nạp catalog
/// một lần ⇒ thiếu bước này giọng mới rơi về giọng mặc định).
@MainActor
enum VieNeuNanoVoiceCreator {
    enum CreateError: LocalizedError {
        case engineUnavailable

        var errorDescription: String? { "Không dựng được engine VieNeu." }
    }

    /// `sourceTurboVoiceId` = giọng Turbo mà bản Nano này nhân bản từ đó (cặp của đọc lai); `nil` ở sheet nhân bản.
    @discardableResult
    static func create(
        name: String,
        sampleURL: URL,
        sourceTurboVoiceId: String? = nil,
        denoise: Bool = true,
        onStage: (@Sendable (VieNeuVoiceCloner.Stage) -> Void)? = nil
    ) async throws -> VieNeuCustomVoiceStore.Record {
        guard let service = VieNeuTTSService.shared else { throw CreateError.engineUnavailable }
        let enrollment = try await service.enrollVoice(sampleURL: sampleURL, denoise: denoise, onStage: onStage)
        // Mẫu giữ lại = đoạn đã tiền xử lý, nhất quán với embedding vừa tạo.
        let processedURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("vieneu-nano-sample-\(UUID().uuidString).wav")
        try WAVEncoder.encodePCM16(
            samples: enrollment.processedSamples,
            sampleRate: Int(enrollment.processedSampleRate.rounded())
        ).write(to: processedURL, options: .atomic)
        defer { try? FileManager.default.removeItem(at: processedURL) }
        let record = try service.customVoiceStore.add(
            name: name,
            speakerEmbedding: enrollment.speakerEmbedding,
            style: enrollment.style,
            sampleSourceURL: processedURL,
            sourceTurboVoiceId: sourceTurboVoiceId,
            samplePreprocessed: enrollment.isDenoised
        )
        do {
            try service.refreshVoiceCatalog()
        } catch {
            AppLogger.shared.log("❌ [VieNeuClone] Nạp lại danh sách giọng Nano lỗi: \(error.localizedDescription)")
        }
        return record
    }
}
