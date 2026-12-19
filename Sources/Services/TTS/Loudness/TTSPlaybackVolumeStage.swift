import Accelerate
import Foundation

/// Bước **chuẩn hoá âm lượng lúc phát** của tiếng trình đọc offline (1.3.1294 nhân theo %; 1.3.1393 chuẩn hoá về mốc
/// ext g.tts, anh Bửu duyệt): đo RMS phần tiếng nói của từng đoạn sinh ra rồi kéo về **−17,8 dBFS** (mốc 100 % =
/// ext Google Translate TTS đo −17,6…−17,9 dBFS / −19,3 LUFS), nhân tiếp hệ số % người dùng chọn (khác 100 % thì
/// nhân tương đối quanh mốc như trước). Trước đây các trình lệch nhau rõ: DongLao nhỏ hơn mốc 2,5–3,7 dB, Nano to
/// hơn 0,7–1,0 dB, Turbo nhỏ hơn 0,2–1,8 dB, vtts to hơn ~0,8 dB (tự kéo về −17 dBFS ở `VttsLoudness`, bước này
/// hạ nốt 0,8 dB), ViPocket to hơn ~2,5 LUFS, NghiTTS dao động theo đỉnh.
///
/// - Đo như vtts: khung 20 ms, bỏ khung dưới −45 dBFS; đoạn có tiếng thật dưới 0,4 s thì **không chuẩn hoá**
///   (tránh bơm tiếng thở / một tiếng ngắn) — chỉ nhân % người dùng chọn như cũ.
/// - Gain bù chuẩn hoá giới hạn **±12 dB**; sau khi nhân luôn ghìm đỉnh mềm về −1 dBFS (`TTSPeakLimiter`) nếu
///   có mẫu vượt trần, kể cả khi gain tổng < 1 mà đỉnh gốc đã cao (NghiTTS).
/// - Chỗ gọi: hàng đợi phát offline + đoạn giọng dự phòng (`TTSManager+OfflineVolume`), nút ▶ thử giọng
///   (`TTSVoicePreviewPlayer`, `VieNeuVoicePreviewPlayer`). Chuẩn hoá **lúc phát** nên tiếng trong bộ đệm /
///   khoá tổng hợp giữ nguyên: đổi % không tổng hợp lại, đoạn đệm dùng lại vẫn đúng mức, không đổi tốc độ.
///
/// Chỉ nhận WAV PCM 16 bit (khuôn `WAVEncoder` — mọi trình đọc offline đều ghi bằng nó); khuôn khác ⇒ trả nguyên.
/// Mẫu đọc / ghi theo thứ tự byte của máy (little-endian trên iPhone, đúng thứ tự WAV).
enum TTSPlaybackVolumeStage {
    struct Result {
        let data: Data
        /// `false` ⇒ `data` là bản gốc (hệ số 1 hoặc không phải PCM16).
        let applied: Bool
        /// Mức ghìm sâu nhất (dB, ≤ 0; 0 = không ghìm).
        let limitDb: Float
        let milliseconds: Double
        let sampleCount: Int
        /// Gain bù chuẩn hoá đã áp (dB, đã kẹp ±12; 0 = đoạn quá ngắn / không đo được).
        var normalizationGainDb: Float = 0
        /// RMS tiếng nói đo được trước chuẩn hoá (dBFS); `nil` = không đủ tiếng để đo.
        var speechRMSDb: Float? = nil
    }

    static let peakCeilingDb: Float = -1
    /// Mốc RMS tiếng nói ở 100 % — ext g.tts.
    static let targetSpeechRMSDb: Float = -17.8
    static let maxNormalizationGainDb: Float = 12
    static let speechFrameFloorDb: Float = -45
    static let frameSeconds = 0.02
    static let minimumSpeechSeconds = 0.4

    static func apply(_ data: Data, factor: Float) -> Result {
        let unchanged = Result(data: data, applied: false, limitDb: 0, milliseconds: 0, sampleCount: 0)
        guard factor > 0, let layout = PCM16Layout(data) else { return unchanged }
        let started = ProcessInfo.processInfo.systemUptime

        var pcm = [Int16](repeating: 0, count: layout.sampleCount)
        data.withUnsafeBytes { raw in
            pcm.withUnsafeMutableBytes { destination in
                destination.copyMemory(from: UnsafeRawBufferPointer(rebasing: raw[layout.payloadRange]))
            }
        }
        var samples = vDSP.multiply(Float(1) / 32768, vDSP.integerToFloatingPoint(pcm, floatingPointType: Float.self))
        // Đo trên bản gốc (chưa nhân %) rồi mới tính gain tổng = bù chuẩn hoá × % người dùng.
        let speechRMSDb = speechRMSDb(samples, sampleRate: layout.sampleRate, channels: layout.channels)
        let normalizationGainDb = speechRMSDb.map {
            min(maxNormalizationGainDb, max(-maxNormalizationGainDb, targetSpeechRMSDb - $0))
        } ?? 0
        let totalFactor = factor * Float(pow(10, Double(normalizationGainDb) / 20))
        if abs(totalFactor - 1) <= 0.001, vDSP.maximumMagnitude(samples) <= Float(pow(10, Double(peakCeilingDb) / 20)) {
            return unchanged
        }
        samples = vDSP.multiply(totalFactor, samples)
        // Mẫu xen kẽ của nhiều kênh coi như một dãy ⇒ cửa sổ ±5 ms tính theo số mẫu / giây của cả dãy.
        let limitDb = TTSPeakLimiter.limit(
            &samples, sampleRate: layout.sampleRate * layout.channels, ceilingDb: peakCeilingDb
        )
        samples = vDSP.clip(vDSP.multiply(32768, samples), to: -32768...32767)
        vDSP.convertElements(of: samples, to: &pcm, rounding: .towardNearestInteger)

        var output = data
        output.withUnsafeMutableBytes { raw in
            pcm.withUnsafeBytes { source in
                UnsafeMutableRawBufferPointer(rebasing: raw[layout.payloadRange]).copyMemory(from: source)
            }
        }
        let elapsed = (ProcessInfo.processInfo.systemUptime - started) * 1_000
        return Result(
            data: output, applied: true, limitDb: limitDb, milliseconds: elapsed,
            sampleCount: layout.sampleCount, normalizationGainDb: normalizationGainDb,
            speechRMSDb: speechRMSDb
        )
    }

    /// RMS (dBFS) của các khung 20 ms có tiếng (khung trên −45 dBFS, như `VttsLoudness`); `nil` khi tổng
    /// thời lượng có tiếng dưới 0,4 s. Khung tính theo **khung âm thanh** (mẫu × kênh) để stereo không
    /// bị tính đôi thời lượng.
    private static func speechRMSDb(_ samples: [Float], sampleRate: Int, channels: Int) -> Float? {
        let frame = max(1, Int(Double(sampleRate) * frameSeconds)) * max(1, channels)
        let floorEnergy = Float(pow(10, Double(speechFrameFloorDb) / 10)) * Float(frame)
        var energy: Float = 0
        var speechCount = 0
        var start = 0
        while start + frame <= samples.count {
            let frameEnergy = vDSP.sumOfSquares(samples[start..<(start + frame)])
            if frameEnergy > floorEnergy {
                energy += frameEnergy
                speechCount += frame
            }
            start += frame
        }
        let speechSeconds = Double(speechCount) / Double(max(1, channels)) / Double(sampleRate)
        guard speechCount > 0, speechSeconds >= minimumSpeechSeconds else { return nil }
        let rms = (energy / Float(speechCount)).squareRoot()
        return Float(20 * log10(Double(max(rms, 1e-9))))
    }

    /// Vị trí phần mẫu của một WAV PCM 16 bit: duyệt các khối RIFF tìm `fmt ` và `data` (không giả định header 44 byte).
    private struct PCM16Layout {
        let sampleRate: Int
        let channels: Int
        /// Chỉ số byte tính từ đầu `data` (đã trừ `startIndex`), độ dài chẵn.
        let payloadRange: Range<Int>

        var sampleCount: Int { payloadRange.count / 2 }

        init?(_ data: Data) {
            let bytes = [UInt8](data.prefix(4_096))
            func uint(_ offset: Int, _ size: Int) -> Int {
                (0..<size).reduce(0) { value, index in value | Int(bytes[offset + index]) << (8 * index) }
            }
            func tag(_ offset: Int) -> String { String(decoding: bytes[offset..<offset + 4], as: UTF8.self) }
            guard bytes.count >= 12, tag(0) == "RIFF", tag(8) == "WAVE" else { return nil }

            var offset = 12
            var format: (sampleRate: Int, channels: Int)?
            while offset + 8 <= bytes.count {
                let size = uint(offset + 4, 4)
                let body = offset + 8
                switch tag(offset) {
                case "fmt ":
                    guard size >= 16, body + 16 <= bytes.count,
                          uint(body, 2) == 1, uint(body + 14, 2) == 16 else { return nil }
                    format = (uint(body + 4, 4), uint(body + 2, 2))
                case "data":
                    guard let format, format.sampleRate > 0, format.channels > 0 else { return nil }
                    // Bộ ghi kiểu luồng có khi để kích thước 0 / quá cỡ ⇒ lấy tới hết dữ liệu.
                    let available = data.count - body
                    let length = (size > 0 && size <= available ? size : available) & ~1
                    guard length > 0 else { return nil }
                    sampleRate = format.sampleRate
                    channels = format.channels
                    payloadRange = body..<(body + length)
                    return
                default:
                    break
                }
                offset = body + size + (size & 1)
            }
            return nil
        }
    }
}
