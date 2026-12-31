import Foundation
import CryptoKit

internal enum TTSSynthesisIdentity {
    /// Computes a deterministic SHA-256 digest string for a TTS synthesis request.
    /// Uses unambiguous byte framing (length-prefixed strings and 64-bit integers)
    /// to avoid hash collisions between adjacent fields.
    internal static func computeKey(
        chapterURL: String,
        chapterIndex: Int,
        paragraphIndex: Int,
        finalText: String,
        engine: String,
        voice: String,
        extensionFingerprint: String? = nil,
        // 1.3.465: tốc độ **tổng hợp** (thứ truyền vào engine) thay đổi số frame của vòng Euler ⇒
        // hai audio khác tốc độ tổng hợp là **hai kết quả khác nhau**. Thiếu trường này thì khoá trùng
        // nhau và audio tốc độ cũ được trả cho yêu cầu tốc độ mới — nghe sai mà không có lỗi nào.
        synthesisSpeed: Double = 1.0
    ) -> String {
        var hasher = SHA256()

        func appendString(_ str: String) {
            let data = Data(str.utf8)
            var count = UInt64(data.count).littleEndian
            hasher.update(data: Data(bytes: &count, count: MemoryLayout<UInt64>.size))
            if !data.isEmpty {
                hasher.update(data: data)
            }
        }

        func appendInt(_ val: Int) {
            var v = Int64(val).littleEndian
            hasher.update(data: Data(bytes: &v, count: MemoryLayout<Int64>.size))
        }

        appendString(chapterURL)
        appendInt(chapterIndex)
        appendInt(paragraphIndex)
        appendString(finalText)
        // `vieneu` có hai model (Nano / Turbo) dưới cùng một `tool` ⇒ gắn model vào tên engine **tại đây** (một chỗ cho
        // mọi nơi tính khoá: refill, prefetch chương kế, prefix chương kế). Thiếu nó thì đổi model vẫn trúng audio cũ của
        // model kia. Nano giữ nguyên `"vieneu"` nên khoá cũ không đổi.
        // ViPocket gắn phiên bản model (`vipocket-v2-fp16`, khuôn VieNeu Turbo): đổi model/giọng
        // là đổi tiếng, khoá cũ không được phát lại. Tiền tố trùng khoá mặc định của service.
        // VietTiny gắn phiên bản bundle (`viettiny-v0.6.1`, khuôn ViPocket): đổi bundle là đổi tiếng.
        // DongLao gắn phiên bản model + route decoder (`donglao-allq8-coreml` / `-ggml`, khuôn
        // ViPocket): đổi độ chính xác model hay route là đổi tiếng, đệm cũ không phát lại.
        appendString(engine == ViPocketModelStore.tool
            ? "vipocket-v2-fp16"
            : engine == VietTinyModelStore.tool
                ? "viettiny-v0.6.1"
                    : engine == DongLaoModelStore.tool
                        ? "donglao-allq8-\(DongLaoCoreMLRoute.synthesisKeyComponent)"
                        : VieNeuModelChoice.synthesisEngineIdentity(forEngine: engine, voice: voice, text: finalText))
        appendString(voice)

        // Ô cũ của cao độ Google TTS (đã gỡ — `GoogleTTSRetirement`): giữ số 0 để khoá của mọi engine còn lại không đổi.
        appendInt(0)
        appendString(extensionFingerprint ?? "")
        // Nhân 100 rồi làm tròn để hai giá trị gần nhau không vô tình rơi vào cùng một khoá vì sai số dấu chấm động.
        appendInt(Int((synthesisSpeed * 100).rounded()))

        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
