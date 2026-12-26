import Foundation

/// Một câu thuyết minh đã tổng hợp (WAV), đã cắt khoảng lặng hai đầu.
struct VideoDubbingClip: Sendable {
    /// Chữ đã đọc: phụ đề dịch lại thì chữ đổi, câu cũ phải bỏ.
    let text: String
    let data: Data
    let duration: Double

    static func make(text: String, option: CloneSampleSynthesizer.Option) async throws -> VideoDubbingClip {
        let decoded = try await CloneSampleSynthesizer.synthesizeChunk(option, text: text)
        let samples = CloneSampleSynthesizer.trimSilence(decoded.samples, sampleRate: decoded.sampleRate)
        guard !samples.isEmpty, decoded.sampleRate > 0 else { throw CloneSampleSynthesizer.Failure.emptyAudio }
        return VideoDubbingClip(
            text: text,
            data: WAVEncoder.encodePCM16(samples: samples, sampleRate: Int(decoded.sampleRate.rounded()), channels: 1),
            duration: Double(samples.count) / decoded.sampleRate
        )
    }
}
