import Accelerate
import Foundation

/// Bước **nhân âm lượng lúc phát** của tiếng trình đọc offline (1.3.1285): nhân mọi mẫu PCM16 của WAV với hệ số của
/// `TTSOfflineVolumeSettings` ngay trước khi tạo `AVAudioPlayer`. Anh Bửu chọn "nhân âm lượng" thay cho `AVAudioPlayer.volume`
/// (volume của iOS chỉ hạ được, không to hơn 100 %) — và nhân ở **mọi** mức, kể cả dưới 100 %, cho một cách làm duy nhất.
/// Trên 100 % ghìm đỉnh mềm về −1 dBFS (`TTSPeakLimiter`) trước khi ghi lại PCM16; ≤ 100 % không mẫu nào vượt 0 dBFS nên chỉ nhân.
///
/// Chỗ gọi: hàng đợi phát offline + đoạn của giọng dự phòng trên trình phát online (`TTSManager+OfflineVolume`), hai nút ▶ thử
/// giọng. Tiếng đã tổng hợp / trong bộ đệm giữ nguyên ⇒ đổi mức không phải tổng hợp lại. vtts vẫn tự kéo về −17 dBFS
/// (`VttsLoudness`) trước bước này.
///
/// Chỉ nhận WAV PCM 16 bit (khuôn `WAVEncoder` — mọi trình đọc offline đều ghi bằng nó); khuôn khác ⇒ trả nguyên, không lỗi.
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
    }

    static let peakCeilingDb: Float = -1

    static func apply(_ data: Data, factor: Float) -> Result {
        let unchanged = Result(data: data, applied: false, limitDb: 0, milliseconds: 0, sampleCount: 0)
        guard abs(factor - 1) > 0.001, factor > 0, let layout = PCM16Layout(data) else { return unchanged }
        let started = ProcessInfo.processInfo.systemUptime

        var pcm = [Int16](repeating: 0, count: layout.sampleCount)
        data.withUnsafeBytes { raw in
            pcm.withUnsafeMutableBytes { destination in
                destination.copyMemory(from: UnsafeRawBufferPointer(rebasing: raw[layout.payloadRange]))
            }
        }
        var samples = vDSP.multiply(factor / 32768, vDSP.integerToFloatingPoint(pcm, floatingPointType: Float.self))
        var limitDb: Float = 0
        if factor > 1 {
            // Mẫu xen kẽ của nhiều kênh coi như một dãy ⇒ cửa sổ ±5 ms tính theo số mẫu / giây của cả dãy.
            limitDb = TTSPeakLimiter.limit(&samples, sampleRate: layout.sampleRate * layout.channels, ceilingDb: peakCeilingDb)
        }
        samples = vDSP.clip(vDSP.multiply(32768, samples), to: -32768...32767)
        vDSP.convertElements(of: samples, to: &pcm, rounding: .towardNearestInteger)

        var output = data
        output.withUnsafeMutableBytes { raw in
            pcm.withUnsafeBytes { source in
                UnsafeMutableRawBufferPointer(rebasing: raw[layout.payloadRange]).copyMemory(from: source)
            }
        }
        let elapsed = (ProcessInfo.processInfo.systemUptime - started) * 1_000
        return Result(data: output, applied: true, limitDb: limitDb, milliseconds: elapsed, sampleCount: layout.sampleCount)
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
