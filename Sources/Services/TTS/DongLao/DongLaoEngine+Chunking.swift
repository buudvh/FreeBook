import Foundation

/// Cắt chunk chữ + cắt lặng/ghìm đỉnh của `DongLaoEngine`. Tách file để
/// `DongLaoEngine.swift` dưới trần 400 dòng.
extension DongLaoEngine {
    // MARK: - Cắt chunk

    /// Cắt chữ đã qua pipeline thành chunk ≤180 ký tự: ghép câu nguyên vẹn trước, câu quá
    /// dài thì cắt ở dấu ngắt `,;:` rồi khoảng trắng. Mỗi chunk thiếu dấu kết câu thì thêm
    /// "." — model cần dấu cuối để hạ giọng / dừng đúng chỗ.
    static func chunkText(_ text: String) -> [String] {
        let sentences = splitSentences(text)
        var chunks: [String] = []
        var current = ""
        for sentence in sentences {
            for piece in splitLong(sentence) {
                if current.isEmpty {
                    current = piece
                } else if current.count + 1 + piece.count <= maxChunkCharacters {
                    current += " " + piece
                } else {
                    chunks.append(current)
                    current = piece
                }
            }
        }
        if !current.isEmpty { chunks.append(current) }
        return chunks.map(ensureTerminalPunctuation)
    }

    private static func splitSentences(_ text: String) -> [String] {
        var sentences: [String] = []
        var current = ""
        for character in text {
            current.append(character)
            if ".!?…".contains(character) {
                let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { sentences.append(trimmed) }
                current = ""
            }
        }
        let tail = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty { sentences.append(tail) }
        return sentences
    }

    private static func splitLong(_ sentence: String) -> [String] {
        guard sentence.count > maxChunkCharacters else { return [sentence] }
        var pieces: [String] = []
        var rest = Substring(sentence)
        while rest.count > maxChunkCharacters {
            let window = rest.prefix(maxChunkCharacters)
            let cut = window.lastIndex(where: { ",;:".contains($0) })
                ?? window.lastIndex(where: { $0 == " " })
                ?? window.index(before: window.endIndex)
            let piece = rest[...cut].trimmingCharacters(in: .whitespaces)
            if !piece.isEmpty { pieces.append(piece) }
            rest = rest[rest.index(after: cut)...]
                .drop(while: { $0 == " " })
        }
        let tail = rest.trimmingCharacters(in: .whitespaces)
        if !tail.isEmpty { pieces.append(tail) }
        return pieces
    }

    private static func ensureTerminalPunctuation(_ chunk: String) -> String {
        guard let last = chunk.last, !".!?…".contains(last) else { return chunk }
        return chunk + "."
    }

    /// Cắt lặng đầu / cuối chunk (ngưỡng thấp, giữ đệm 20 ms) để nối chunk không hụt nhịp.
    static func trimSilence(_ samples: [Float], sampleRate: Int) -> [Float] {
        let threshold: Float = 0.002
        guard let first = samples.firstIndex(where: { abs($0) > threshold }),
              let last = samples.lastIndex(where: { abs($0) > threshold }) else {
            return samples
        }
        let pad = sampleRate / 50
        let start = max(0, first - pad)
        let end = min(samples.count, last + pad + 1)
        return Array(samples[start..<end])
    }

    /// Không kéo gain (chưa đo mức gốc của DongLao trên máy thật); chỉ ghìm đỉnh 0,98.
    static func clampPeak(_ samples: inout [Float]) {
        var peak: Float = 0
        for sample in samples { peak = max(peak, abs(sample)) }
        guard peak > 0.98 else { return }
        let scale = 0.98 / peak
        for index in samples.indices { samples[index] *= scale }
    }
}
