import AVFoundation
import Foundation

/// Ghi giọng **Siri / hệ thống thành file mẫu** cho clone từ TTS khác (1.3.1394):
/// `AVSpeechSynthesizer.write(_:toBufferCallback:)` trả PCM từng đệm, đệm rỗng là xong — gom mono
/// float rồi trả như một đoạn tổng hợp thường. Giọng không ghi được (một số giọng hệ thống chỉ phát
/// trực tiếp) ⇒ lỗi rõ ràng sau hạn 60 giây, không treo sheet. Huỷ `Task` ⇒ `stopSpeaking`.
enum SiriSampleWriter {
    enum Failure: LocalizedError {
        case voiceUnavailable
        case timedOut
        case empty

        var errorDescription: String? {
            switch self {
            case .voiceUnavailable: return "Giọng Siri này không còn trên máy — chọn giọng khác."
            case .timedOut: return "Giọng Siri không ghi được thành file mẫu (quá 60 giây) — chọn giọng nguồn khác."
            case .empty: return "Giọng Siri không tạo ra tiếng."
            }
        }
    }

    static func write(text: String, identifier: String) async throws -> VieNeuAudioResampler.Decoded {
        guard let voice = AVSpeechSynthesisVoice(identifier: identifier) else {
            throw Failure.voiceUnavailable
        }
        let box = Box()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                box.begin(continuation: continuation, voice: voice, text: text)
            }
        } onCancel: {
            box.cancel()
        }
    }

    /// Trạng thái một lượt ghi — callback của synthesizer chạy trên hàng đợi riêng nên khoá mọi truy cập.
    private final class Box: @unchecked Sendable {
        private let lock = NSLock()
        private var synthesizer: AVSpeechSynthesizer?
        private var continuation: CheckedContinuation<VieNeuAudioResampler.Decoded, Error>?
        private var samples: [Float] = []
        private var sampleRate = 0.0
        private var finished = false

        func begin(
            continuation: CheckedContinuation<VieNeuAudioResampler.Decoded, Error>,
            voice: AVSpeechSynthesisVoice,
            text: String
        ) {
            let synthesizer = AVSpeechSynthesizer()
            lock.lock()
            self.continuation = continuation
            self.synthesizer = synthesizer
            lock.unlock()
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 60) { [weak self] in
                self?.finish(.failure(Failure.timedOut))
            }
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = voice
            synthesizer.write(utterance) { [weak self] buffer in
                guard let self, let pcm = buffer as? AVAudioPCMBuffer else { return }
                if pcm.frameLength == 0 {
                    self.finishWithSamples()
                    return
                }
                guard let channels = pcm.floatChannelData else { return }
                let frames = Int(pcm.frameLength)
                let channelCount = Int(pcm.format.channelCount)
                var mono = [Float](repeating: 0, count: frames)
                for channel in 0..<channelCount {
                    let data = channels[channel]
                    for frame in 0..<frames {
                        mono[frame] += data[frame] / Float(max(1, channelCount))
                    }
                }
                self.lock.lock()
                if self.sampleRate == 0 { self.sampleRate = pcm.format.sampleRate }
                self.samples += mono
                self.lock.unlock()
            }
        }

        func cancel() {
            lock.lock()
            let synthesizer = self.synthesizer
            lock.unlock()
            synthesizer?.stopSpeaking(at: .immediate)
            finish(.failure(CancellationError()))
        }

        private func finishWithSamples() {
            lock.lock()
            let result = VieNeuAudioResampler.Decoded(samples: samples, sampleRate: sampleRate)
            lock.unlock()
            finish(result.samples.isEmpty || result.sampleRate <= 0
                ? .failure(Failure.empty) : .success(result))
        }

        private func finish(_ result: Result<VieNeuAudioResampler.Decoded, Error>) {
            lock.lock()
            guard !finished else { lock.unlock(); return }
            finished = true
            let continuation = self.continuation
            self.continuation = nil
            let synthesizer = self.synthesizer
            self.synthesizer = nil
            lock.unlock()
            if case .failure = result { synthesizer?.stopSpeaking(at: .immediate) }
            continuation?.resume(with: result)
        }
    }
}
