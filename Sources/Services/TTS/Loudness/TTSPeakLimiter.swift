import Accelerate
import Foundation

/// **Ghìm đỉnh mềm** cho bước nhân âm lượng lúc phát (`TTSPlaybackVolumeStage`, 1.3.1285): sau khi kéo to, mọi mẫu ≤ trần
/// (−1 dBFS) mà không kẹp cứng (kẹp cứng ⇒ rè lẹt xẹt).
///
/// Cùng phép tính với bước 3 của `VttsLoudness` (anh Bửu đã nghe ở vtts từ 1.3.1036): mức cần của từng mẫu vượt trần giữ cực
/// tiểu trong ±5 ms, trung bình trượt ±5 ms (hạ trước đỉnh, mượt), nhả theo hàm mũ 80 ms. Tại mỗi đỉnh hệ số ≤ mức cần (mọi
/// mẫu trong cửa sổ trung bình đều đã ≤ mức cần của đỉnh) ⇒ không vượt trần. Khác ở cách tính cực tiểu ±5 ms: hàng đợi đơn
/// điệu, O(n) — bản của vtts quét ±5 ms quanh **từng** mẫu vượt trần, kéo 150 % thì nhiều mẫu vượt trần mà bước này chạy trên
/// main lúc đưa đoạn vào trình phát. Kết quả trùng (cực tiểu là phép tính đúng, không làm tròn). `VttsLoudness` giữ bản cũ.
enum TTSPeakLimiter {
    static let lookaheadSeconds = 0.005
    static let releaseSeconds = 0.08

    /// Sửa `samples` tại chỗ; trả mức ghìm sâu nhất (dB, ≤ 0; 0 = không ghìm). Không mẫu nào vượt trần ⇒ không đụng gì.
    @discardableResult
    static func limit(_ samples: inout [Float], sampleRate: Int, ceilingDb: Float) -> Float {
        guard !samples.isEmpty, sampleRate > 0 else { return 0 }
        let ceiling = Float(pow(10, Double(ceilingDb) / 20))
        guard vDSP.maximumMagnitude(samples) > ceiling else { return 0 }
        let count = samples.count
        let reach = max(1, Int(Double(sampleRate) * lookaheadSeconds))

        // Mức cần của từng mẫu: trần / biên độ, mẫu dưới trần (kể cả 0 ⇒ +∞) kẹp về 1.
        let needed = vDSP.clip(vDSP.divide(ceiling, vDSP.absolute(samples)), to: 0...1)
        let held = slidingMinimum(needed, reach: reach)

        // Trung bình trượt cửa sổ [i − reach, i + reach] + nhả theo hàm mũ; hệ số chỉ tụt theo trung bình, lên dần.
        let release = 1 - exp(-1 / (releaseSeconds * Double(sampleRate)))
        var windowSum = 0.0
        var windowCount = 0
        for neighbour in 0...min(reach, count - 1) {
            windowSum += Double(held[neighbour])
            windowCount += 1
        }
        var gain = 1.0
        var deepest = 1.0
        for index in 0..<count {
            gain = min(windowSum / Double(windowCount), gain + (1 - gain) * release)
            samples[index] *= Float(gain)
            deepest = min(deepest, gain)
            let entering = index + reach + 1
            if entering < count {
                windowSum += Double(held[entering])
                windowCount += 1
            }
            let leaving = index - reach
            if leaving >= 0 {
                windowSum -= Double(held[leaving])
                windowCount -= 1
            }
        }
        return Float(20 * log10(max(deepest, 1e-9)))
    }

    /// `result[i]` = cực tiểu của `values[i − reach … i + reach]` (cắt theo hai đầu mảng). Hàng đợi chỉ số có giá trị tăng dần:
    /// mỗi chỉ số vào / ra đúng một lần.
    private static func slidingMinimum(_ values: [Float], reach: Int) -> [Float] {
        let count = values.count
        var result = [Float](repeating: 1, count: count)
        var queue = [Int32](repeating: 0, count: count)
        var head = 0
        var tail = 0
        var next = 0
        for index in 0..<count {
            let upper = min(count - 1, index + reach)
            while next <= upper {
                let value = values[next]
                while tail > head, values[Int(queue[tail - 1])] >= value { tail -= 1 }
                queue[tail] = Int32(next)
                tail += 1
                next += 1
            }
            while Int(queue[head]) < index - reach { head += 1 }
            result[index] = values[Int(queue[head])]
        }
        return result
    }
}
