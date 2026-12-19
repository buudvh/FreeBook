import Foundation

/// Khử nhiễu mẫu giọng trước khi nhân bản cho VieNeu Nano (1.3.1392) và Turbo — chép `OnnxDenoiser.denoise` của upstream
/// (`src/vieneu/_v3_turbo_engine/onnx_denoiser.py`). Upstream ghi lý do: mẫu có nhiễu đẩy speaker embedding ra ngoài
/// phân bố huấn luyện (dữ liệu huấn luyện đã khử nhiễu), dễ làm model "nói mãi không dừng" lúc đọc.
///
/// ```text
/// wav = soxr.resample(wav, sr, 44100)          # ở đây: AVAudioConverter (VieNeuAudioResampler), không trùng bit với soxr
/// length  = len(wav)
/// abs_max = max(max|wav|, 1e-7);  w = wav / abs_max
/// w = pad(w, (0, 441))                          # npad của resemble-enhance
/// x = w / (max|w| + 1e-7)                       # _forward chuẩn hoá LẦN HAI — giữ đúng như upstream
/// mag, cos, sin = |stft(x)|, cos∠, sin∠
/// sep_mag, sep_cos, sep_sin = denoiser(mag, cos, sin)
/// o = istft(sep_mag · (sep_cos + i·sep_sin), out_len = len(x))
/// return o[:length] · abs_max                   # mono 44,1 kHz
/// ```
/// Upstream chạy một khối (≤ ~30 s) — mẫu Turbo ≤ 8 giây, mẫu Nano ≤ 30 giây. **Không chạy một khối dài ở đây**
/// (1.3.1396): activation của graph denoiser phình theo số khung STFT, đo trên máy dev mẫu 29,5 s đỉnh RSS
/// ~1,9 GB so với ~0,85 GB ở khối 8 s — clone Nano mẫu dài trên iPhone 11 bị hệ thống giết app (log trống,
/// không có dòng lỗi). Mẫu dài hơn `chunkSeconds` được chia khối chồng lấn `overlapSeconds`, khử nhiễu từng
/// khối rồi cộng chồng mờ dần ở vùng chồng; chuẩn hoá đỉnh tính trên **toàn mẫu** để các khối không lệch mức.
enum VieNeuReferenceDenoiser {
    static let sampleRate = 44_100.0
    /// `npad = 441` của `inference_chunk` (resemble-enhance).
    static let trailingPad = 441
    /// Trần độ dài một khối khử nhiễu — bằng trần mẫu Turbo đã chạy ổn trên máy thật.
    static let chunkSeconds = 8.0
    /// Vùng chồng giữa hai khối liên tiếp, mờ dần tuyến tính khi cộng chồng để khỏi đứt tiếng ở mối nối.
    static let overlapSeconds = 1.0

    struct Output {
        /// Mono 44,1 kHz, cùng độ dài với mẫu sau khi lấy lại tần số.
        let samples: [Float]
        let stftFrames: Int
    }

    static func denoise(_ samples: [Float], sampleRate sourceRate: Double, runtime: VieNeuONNXRuntime) throws -> Output {
        let resampled = try VieNeuAudioResampler.resample(samples, from: sourceRate, to: Self.sampleRate)
        guard resampled.count > VieNeuDenoiserSTFT.fftLength / 2 else {
            throw VieNeuONNXRuntime.RuntimeError.failure("denoiser: mẫu quá ngắn (\(resampled.count) mẫu ở 44,1 kHz)")
        }
        let absMax = max(peak(of: resampled), 1e-7)
        let chunkCount = Int(chunkSeconds * sampleRate)
        guard resampled.count > chunkCount else {
            return try denoiseChunk(resampled, absMax: absMax, runtime: runtime)
        }
        // Chia khối chồng lấn: bước nhảy = khối − chồng, khối cuối lùi lại cho đủ dài thay vì để mẩu cụt.
        let overlapCount = Int(overlapSeconds * sampleRate)
        let step = chunkCount - overlapCount
        var starts: [Int] = []
        var start = 0
        while start + chunkCount < resampled.count {
            starts.append(start)
            start += step
        }
        starts.append(resampled.count - chunkCount)
        AppLogger.shared.log(
            "🎙️ [VieNeuDenoiser] Mẫu \(String(format: "%.1f", Double(resampled.count) / sampleRate)) s " +
            "⇒ khử nhiễu \(starts.count) khối ≤ \(String(format: "%.0f", chunkSeconds)) s chồng \(String(format: "%.0f", overlapSeconds)) s"
        )
        var output = [Float](repeating: 0, count: resampled.count)
        var weights = [Float](repeating: 0, count: resampled.count)
        var totalFrames = 0
        for (index, chunkStart) in starts.enumerated() {
            let chunk = Array(resampled[chunkStart..<(chunkStart + chunkCount)])
            let cleaned = try denoiseChunk(chunk, absMax: absMax, runtime: runtime)
            totalFrames += cleaned.stftFrames
            for offset in 0..<chunkCount {
                // Mờ dần ở vùng chồng đầu/cuối khối, trừ hai đầu toàn mẫu.
                var weight: Float = 1
                if index > 0, offset < overlapCount {
                    weight = min(weight, Float(offset + 1) / Float(overlapCount + 1))
                }
                if index < starts.count - 1, offset >= chunkCount - overlapCount {
                    weight = min(weight, Float(chunkCount - offset) / Float(overlapCount + 1))
                }
                output[chunkStart + offset] += cleaned.samples[offset] * weight
                weights[chunkStart + offset] += weight
            }
        }
        for index in output.indices where weights[index] > 0 {
            output[index] /= weights[index]
        }
        guard output.allSatisfy({ $0.isFinite }) else {
            throw VieNeuONNXRuntime.RuntimeError.failure("denoiser trả giá trị không hợp lệ (NaN/Inf)")
        }
        return Output(samples: output, stftFrames: totalFrames)
    }

    /// Một khối ≤ `chunkSeconds` — đúng đường upstream một khối. `absMax` của **toàn mẫu** truyền vào để
    /// mức âm các khối nhất quán; khối đơn (mẫu ngắn) cho kết quả y hệt trước 1.3.1396.
    private static func denoiseChunk(_ resampled: [Float], absMax: Float, runtime: VieNeuONNXRuntime) throws -> Output {
        let length = resampled.count
        var padded = resampled.map { $0 / absMax }
        padded.append(contentsOf: [Float](repeating: 0, count: trailingPad))
        let secondPeak = peak(of: padded) + 1e-7
        let normalized = padded.map { $0 / secondPeak }

        let tables = VieNeuDenoiserSTFT.Tables()
        let spectrum = VieNeuDenoiserSTFT.forward(normalized, tables: tables)
        let polar = VieNeuDenoiserSTFT.polar(spectrum)
        let separated = try runtime.denoise(
            magnitude: polar.magnitude,
            cosine: polar.cosine,
            sine: polar.sine,
            bins: VieNeuDenoiserSTFT.binCount,
            frames: spectrum.frames
        )
        let restored = VieNeuDenoiserSTFT.inverse(
            magnitude: separated.magnitude,
            cosine: separated.cosine,
            sine: separated.sine,
            frames: spectrum.frames,
            outputLength: normalized.count,
            tables: tables
        )
        let output = restored.prefix(length).map { $0 * absMax }
        guard output.allSatisfy({ $0.isFinite }) else {
            throw VieNeuONNXRuntime.RuntimeError.failure("denoiser trả giá trị không hợp lệ (NaN/Inf)")
        }
        return Output(samples: output, stftFrames: spectrum.frames)
    }

    private static func peak(of samples: [Float]) -> Float {
        samples.reduce(Float(0)) { max($0, abs($1)) }
    }
}
