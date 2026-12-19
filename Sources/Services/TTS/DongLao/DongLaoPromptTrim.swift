import Foundation

/// Cắt mẫu giọng về prompt clone DongLao — port `trim_prompt` của upstream
/// (`donglaotts/prompt.py`): bỏ lặng đầu (giữ 0,1 s), mẫu dài hơn tối đa **5 s**
/// (`max_voice_prompt_sec` của model) thì cắt ở **chỗ ngắt** (điểm lặng nhất trong
/// [3 s, 5 s] trên lưới frame 1920 mẫu) thay vì cắt đúng 5 s giữa từ, fade-out 30 ms.
/// Mẫu dài bao nhiêu cũng nhận — cắt ngắn về tối đa, không báo lỗi (anh Bửu 2026-12-19).
enum DongLaoPromptTrim {
    static let maxSeconds = 5.0
    private static let fadeSeconds = 0.03
    private static let hopSeconds = 0.01
    private static let smoothSeconds = 0.06
    private static let pauseMarginDB = 10.0
    private static let leadKeepSeconds = 0.1
    private static let leadDB = 30.0
    private static let minKeepSeconds = 3.0

    struct Result: Sendable {
        let samples: [Float]
        /// Mẫu gốc dài hơn phần giữ lại (đã cắt) — UI báo cho người dùng.
        let wasTrimmed: Bool
        var seconds: Double { Double(samples.count) / Double(DongLaoModelStore.sampleRate) }
    }

    /// `samples` mono float32 ở `DongLaoModelStore.sampleRate` (24 kHz).
    static func trim(_ samples: [Float]) -> Result {
        let sampleRate = DongLaoModelStore.sampleRate
        let frameSize = 1920
        let start = findStart(samples, sampleRate: sampleRate)
        let sliced = Array(samples.dropFirst(start))
        let cut = findCut(sliced, sampleRate: sampleRate, frameSize: frameSize)
        var kept = Array(sliced.prefix(cut))
        let fade = min(kept.count, Int(fadeSeconds * Double(sampleRate)))
        if fade > 1 {
            for index in 0..<fade {
                let gain = 0.5 + 0.5 * cos(Double.pi * Double(index) / Double(fade - 1))
                kept[kept.count - fade + index] *= Float(gain)
            }
        }
        return Result(samples: kept, wasTrimmed: start > 0 || cut < sliced.count)
    }

    // MARK: - Port upstream

    private static func frameDB(_ x: [Float], win: Int, hop: Int) -> [Double] {
        let n = x.count >= win ? max(1, 1 + (x.count - win) / hop) : 1
        return (0..<n).map { frame in
            var sum = 0.0
            for offset in 0..<win {
                let index = min(frame * hop + offset, x.count - 1)
                sum += Double(x[index]) * Double(x[index])
            }
            return 10 * log10(sum / Double(win) + 1e-10)
        }
    }

    private static func findStart(_ wav: [Float], sampleRate: Int) -> Int {
        guard !wav.isEmpty else { return 0 }
        let hop = max(1, Int(hopSeconds * Double(sampleRate)))
        let head = Array(wav.prefix(Int(2.5 * Double(sampleRate))))
        let db = frameDB(head, win: 2 * hop, hop: hop)
        let reference = percentile(frameDB(Array(wav.prefix(5 * sampleRate)), win: 2 * hop, hop: hop), 90)
        guard let first = db.firstIndex(where: { $0 > reference - leadDB }) else { return 0 }
        let start = first * hop - Int(leadKeepSeconds * Double(sampleRate))
        return min(max(0, start), Int(1.5 * Double(sampleRate)))
    }

    private static func findCut(_ wav: [Float], sampleRate: Int, frameSize: Int) -> Int {
        let maxCount = Int(maxSeconds * Double(sampleRate))
        if wav.count <= maxCount {
            return wav.count - wav.count % frameSize
        }
        let hop = max(1, Int(hopSeconds * Double(sampleRate)))
        let win = 2 * hop
        let db = frameDB(Array(wav.prefix(maxCount + win)), win: win, hop: hop)
        let k = max(1, Int((smoothSeconds / hopSeconds).rounded()))
        let smooth = (0..<db.count).map { index -> Double in
            let lo = max(0, index - k / 2)
            let hi = min(db.count, lo + k)
            return db[lo..<hi].reduce(0, +) / Double(hi - lo)
        }
        let last = maxCount - maxCount % frameSize
        let first = min(last, Int(ceil(Double(minKeepSeconds * Double(sampleRate)) / Double(frameSize))) * frameSize)
        var candidates: [Int] = []
        var candidate = first
        while candidate <= last {
            candidates.append(candidate)
            candidate += frameSize
        }
        let levels = candidates.map { smooth[min($0 / hop, smooth.count - 1)] }
        let quietest = levels.min() ?? 0
        // Trong các điểm lặng ngang nhau (chỗ ngắt), lấy điểm muộn nhất: giữ nhiều tiếng nhất.
        let chosen = Array(zip(candidates, levels)).last { $0.1 <= quietest + pauseMarginDB }?.0
        return chosen ?? last
    }

    private static func percentile(_ values: [Double], _ percent: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let rank = percent / 100 * Double(sorted.count - 1)
        let lo = Int(rank.rounded(.down))
        let hi = min(lo + 1, sorted.count - 1)
        return sorted[lo] + (sorted[hi] - sorted[lo]) * (rank - Double(lo))
    }
}
