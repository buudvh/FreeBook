import Foundation

/// Chuẩn bị mẫu giọng thành prompt clone DongLao (tối đa **5 s**,
/// `max_voice_prompt_sec` của model). Cách chọn đoạn + chuẩn hoá âm lượng chốt
/// 2026-12-19 sau khi anh Bửu nghe thử hai mẫu thật (Tuấn Anh / Google TTS, chấm
/// ~70% giống giọng gốc) — thay port `trim_prompt` upstream cũ (luôn lấy đoạn đầu,
/// cắt ở chỗ ngắt trong [3 s, 5 s], không chuẩn hoá âm lượng) vì:
/// - Encoder rất nhạy mức âm: giọng preset nằm quanh RMS tiếng nói **−23 dBFS**,
///   mẫu lệch ±6–12 dB đã lệch embedding rõ (đo rel-L2 0,17 ở −6 dB, 0,32 ở
///   −12 dB); hai mẫu của anh đều **to hơn** dải preset 5–7 dB.
/// - Đoạn đầu mẫu thường nhiều khoảng lặng giữa câu: phần giữ chỉ còn ~3,2–3,4 s
///   tiếng thật, nửa sau mẫu dài bị bỏ hẳn dù có thể tốt hơn.
/// Nay: quét toàn mẫu chọn cửa sổ 5 s **nhiều tiếng thật nhất** (VAD theo mức âm
/// khung 25 ms, bước trượt 0,25 s), cắt lặng đầu (giữ 0,1 s) / lặng đuôi (giữ
/// 0,12 s), fade-out 30 ms, rồi **chuẩn hoá RMS phần tiếng nói về −23 dBFS**
/// (gain giới hạn ±12 dB, đỉnh ghìm ≤ 0,95). Mẫu dài bao nhiêu cũng nhận — tự
/// chọn đoạn tốt nhất, không báo lỗi; chỉ mẫu gần như không có tiếng mới bị từ
/// chối ở `DongLaoVoiceEncoder`.
enum DongLaoPromptTrim {
    static let maxSeconds = 5.0
    /// RMS phần tiếng nói đích — trung vị giọng preset DongLao.
    private static let targetSpeechRMSDB = -23.0
    private static let maxGainDB = 12.0
    private static let peakCap = 0.95
    private static let fadeSeconds = 0.03
    private static let hopSeconds = 0.01
    private static let windowStepSeconds = 0.25
    private static let leadKeepSeconds = 0.1
    private static let tailKeepSeconds = 0.12
    /// Dưới mức này coi như mẫu quá nhỏ — cảnh báo kèm giọng clone.
    private static let quietSpeechRMSDB = -40.0

    struct Result: Sendable {
        let samples: [Float]
        /// Mẫu gốc dài hơn phần giữ lại (đã cắt) — UI báo cho người dùng.
        let wasTrimmed: Bool
        /// Giây tiếng thật trong cửa sổ đã chọn (theo VAD).
        let speechSeconds: Double
        /// RMS phần tiếng nói trước chuẩn hoá (dBFS), đỉnh và gain đã áp (dB).
        let speechRMSDB: Double
        let peak: Double
        let gainDB: Double
        /// Cảnh báo mẫu kém (quá nhỏ / ít tiếng) — nil nếu mẫu ổn.
        let warning: String?
        var seconds: Double { Double(samples.count) / Double(DongLaoModelStore.sampleRate) }
    }

    /// `samples` mono float32 ở `DongLaoModelStore.sampleRate` (24 kHz).
    static func trim(_ samples: [Float]) -> Result {
        let sampleRate = DongLaoModelStore.sampleRate
        let frameSize = 1920
        guard !samples.isEmpty else {
            return Result(samples: [], wasTrimmed: false, speechSeconds: 0,
                          speechRMSDB: -120, peak: 0, gainDB: 0,
                          warning: "Mẫu gần như không có tiếng nói.")
        }
        let hop = max(1, Int(hopSeconds * Double(sampleRate)))
        let db = frameDB(samples, win: Int(0.025 * Double(sampleRate)), hop: hop)
        let threshold = max(percentile(db, 10) + 12, percentile(db, 90) - 35)
        let speech = db.map { $0 > threshold }

        // Cửa sổ 5 s nhiều khung tiếng nhất; hoà thì lấy cửa sổ sớm nhất.
        let windowFrames = Int(maxSeconds / hopSeconds)
        var bestStartFrame = 0
        if speech.count > windowFrames {
            let step = max(1, Int(windowStepSeconds / hopSeconds))
            var bestScore = -1
            var startFrame = 0
            while startFrame + windowFrames <= speech.count {
                let score = speech[startFrame..<(startFrame + windowFrames)]
                    .reduce(0) { $0 + ($1 ? 1 : 0) }
                if score > bestScore {
                    bestScore = score
                    bestStartFrame = startFrame
                }
                startFrame += step
            }
        }
        let windowStart = bestStartFrame * hop
        let windowEnd = min(samples.count, windowStart + Int(maxSeconds * Double(sampleRate)))
        let windowSpeech = Array(
            speech[bestStartFrame..<min(speech.count, bestStartFrame + windowFrames)]
        )
        let speechSeconds = Double(windowSpeech.filter { $0 }.count) * hopSeconds

        // Cắt lặng đầu/đuôi trong cửa sổ, giữ một ít lặng tự nhiên.
        var keptStart = windowStart
        var keptEnd = windowEnd
        if let first = windowSpeech.firstIndex(of: true) {
            keptStart = max(windowStart,
                            windowStart + first * hop - Int(leadKeepSeconds * Double(sampleRate)))
        }
        if let last = windowSpeech.lastIndex(of: true) {
            keptEnd = min(windowEnd,
                          windowStart + (last + 1) * hop + Int(tailKeepSeconds * Double(sampleRate)))
        }
        // Căn lưới frame encoder (1920 mẫu) như upstream.
        let alignedCount = max(0, (keptEnd - keptStart) / frameSize) * frameSize
        var kept = Array(samples[keptStart..<(keptStart + alignedCount)])

        // RMS phần tiếng nói + đỉnh trước chuẩn hoá.
        var speechSum = 0.0
        var speechCount = 0
        var peak = 0.0
        for (offset, sample) in kept.enumerated() {
            let value = Double(sample)
            peak = max(peak, abs(value))
            let frame = (keptStart + offset - windowStart) / hop
            if frame >= 0, frame < windowSpeech.count, windowSpeech[frame] {
                speechSum += value * value
                speechCount += 1
            }
        }
        let speechRMSDB = speechCount > 0
            ? 10 * log10(speechSum / Double(speechCount) + 1e-12) : -120.0

        // Chuẩn hoá về −23 dBFS, gain giới hạn ±12 dB, đỉnh không vượt 0,95.
        var gainDB = min(max(targetSpeechRMSDB - speechRMSDB, -maxGainDB), maxGainDB)
        if peak > 0 {
            gainDB = min(gainDB, 20 * log10(peakCap / peak))
        }
        let gain = Float(pow(10, gainDB / 20))
        if gain != 1 {
            for index in kept.indices { kept[index] *= gain }
        }

        let fade = min(kept.count, Int(fadeSeconds * Double(sampleRate)))
        if fade > 1 {
            for index in 0..<fade {
                let fadeGain = 0.5 + 0.5 * cos(Double.pi * Double(index) / Double(fade - 1))
                kept[kept.count - fade + index] *= Float(fadeGain)
            }
        }

        let warning: String?
        if speechSeconds < 1.0 {
            warning = "Mẫu rất ít tiếng nói rõ — giọng clone có thể kém giống, "
                + "nên thu lại đoạn nói liền mạch hơn."
        } else if speechRMSDB < quietSpeechRMSDB {
            warning = "Mẫu tiếng rất nhỏ — đã nâng âm lượng, nhưng giọng clone có thể kém giống."
        } else {
            warning = nil
        }
        return Result(
            samples: kept,
            wasTrimmed: kept.count < samples.count,
            speechSeconds: speechSeconds,
            speechRMSDB: speechRMSDB,
            peak: peak,
            gainDB: gainDB,
            warning: warning
        )
    }

    // MARK: - Mức âm khung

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

    private static func percentile(_ values: [Double], _ percent: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let rank = percent / 100 * Double(sorted.count - 1)
        let lo = Int(rank.rounded(.down))
        let hi = min(lo + 1, sorted.count - 1)
        return sorted[lo] + (sorted[hi] - sorted[lo]) * (rank - Double(lo))
    }
}
