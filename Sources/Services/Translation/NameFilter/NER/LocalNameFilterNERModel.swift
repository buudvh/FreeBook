import CoreML
import Foundation

/// Model NER (tên người / địa danh / tổ chức, BERT 4 tầng tự train) chạy bằng Core ML: nhận một khúc chữ (≤ 318 token),
/// trả các span `[bắt đầu, kết thúc)` theo scalar của chữ gốc kèm loại. Giải mã y `Model._decode` của
/// `Docs/Plans/ner-tools/run_ourner.py`: **trừ `outsideBias` khỏi logit nhãn O** rồi lấy argmax từng token, token đầu mỗi
/// chữ quyết nhãn B / I cho cả chữ, gộp thành span.
///
/// Đầu vào `input_ids` / `attention_mask` Int32 `[1, 320]` (đệm 0), đầu ra `logits` `[1, 320, 7]`. `MLModel.prediction` an
/// toàn gọi từ nhiều luồng, nhưng bộ lọc gọi tuần tự từng khúc.
final class LocalNameFilterNERModel: @unchecked Sendable {
    enum Kind: Int {
        case person = 1
        case place = 2
        case organization = 3
    }

    struct Span: Equatable {
        let start: Int
        let end: Int
        let kind: Kind
    }

    /// Hằng của model đã train (b = 1: dám gắn nhãn tên hơn — số tốt nhất trên bộ chấm + bộ chốt).
    static let outsideBias: Float = 1.0
    private static let tagCount = 7

    let tokenizer: LocalNameFilterNERTokenizer
    private let model: MLModel
    private let sequence = LocalNameFilterNERTokenizer.maxLength
    private var loggedFailure = false
    private let lock = NSLock()

    init(model: MLModel, tokenizer: LocalNameFilterNERTokenizer) {
        self.model = model
        self.tokenizer = tokenizer
    }

    /// Nhãn argmax từng token (đã trừ bias) của một khúc — dùng cho phép tự kiểm với mẫu golden. `nil` khi model lỗi.
    func tags(of encoding: LocalNameFilterNERTokenizer.Encoding) -> [Int]? {
        let count = encoding.ids.count
        guard count > 0, count <= sequence else { return nil }
        do {
            let ids = try MLMultiArray(shape: [1, NSNumber(value: sequence)], dataType: .int32)
            let mask = try MLMultiArray(shape: [1, NSNumber(value: sequence)], dataType: .int32)
            let idPointer = ids.dataPointer.bindMemory(to: Int32.self, capacity: sequence)
            let maskPointer = mask.dataPointer.bindMemory(to: Int32.self, capacity: sequence)
            for position in 0..<sequence {
                idPointer[position] = position < count ? encoding.ids[position] : 0
                maskPointer[position] = position < count ? 1 : 0
            }
            let input = try MLDictionaryFeatureProvider(dictionary: ["input_ids": ids, "attention_mask": mask])
            let output = try model.prediction(from: input)
            guard let logits = output.featureValue(for: "logits")?.multiArrayValue,
                  logits.shape.count == 3, logits.shape[2].intValue == Self.tagCount else { return nil }
            let strides = logits.strides.map(\.intValue)
            var result: [Int] = []
            result.reserveCapacity(count)
            for token in 0..<count {
                var best = 0
                var bestValue = -Float.infinity
                for tag in 0..<Self.tagCount {
                    var value = Self.value(logits, token * strides[1] + tag * strides[2])
                    if tag == 0 { value -= Self.outsideBias }
                    if value > bestValue {
                        bestValue = value
                        best = tag
                    }
                }
                result.append(best)
            }
            return result
        } catch {
            noteFailure(error)
            return nil
        }
    }

    /// Các span thực thể của một khúc chữ; lỗi model ⇒ rỗng (đã log một lần).
    func spans(of text: String) -> [Span] {
        let encoding = tokenizer.encode(text)
        guard let tags = tags(of: encoding) else { return [] }
        return Self.decode(encoding, tags: tags)
    }

    /// `Model._decode`: nhãn token ⇒ nhãn từng scalar ⇒ span.
    static func decode(_ encoding: LocalNameFilterNERTokenizer.Encoding, tags: [Int]) -> [Span] {
        var perScalar = [Int](repeating: 0, count: encoding.scalars.count)
        for (token, tag) in tags.enumerated() where token < encoding.offsets.count {
            let (start, end) = encoding.offsets[token]
            guard start < end, tag != 0 else { continue }
            let inside = 2 * ((tag + 1) / 2)
            for position in start..<min(end, perScalar.count) {
                perScalar[position] = position == start ? tag : inside
            }
        }
        var spans: [Span] = []
        var current: (start: Int, kind: Kind)?
        for (position, tag) in perScalar.enumerated() {
            guard tag != 0, let kind = Kind(rawValue: (tag + 1) / 2) else {
                if let open = current {
                    spans.append(Span(start: open.start, end: position, kind: open.kind))
                    current = nil
                }
                continue
            }
            let begins = tag % 2 == 1
            if begins || current == nil || current?.kind != kind {
                if let open = current { spans.append(Span(start: open.start, end: position, kind: open.kind)) }
                current = (position, kind)
            }
        }
        if let open = current { spans.append(Span(start: open.start, end: perScalar.count, kind: open.kind)) }
        return spans
    }

    // MARK: - Đọc logit

    /// Đọc một phần tử theo kiểu dữ liệu của mảng (fp16 / fp32 / fp64) — không dùng `Float16` để khỏi phụ thuộc kiến trúc.
    private static func value(_ array: MLMultiArray, _ offset: Int) -> Float {
        switch array.dataType {
        case .float32:
            return array.dataPointer.bindMemory(to: Float.self, capacity: offset + 1)[offset]
        case .double:
            return Float(array.dataPointer.bindMemory(to: Double.self, capacity: offset + 1)[offset])
        case .float16:
            return halfToFloat(array.dataPointer.bindMemory(to: UInt16.self, capacity: offset + 1)[offset])
        default:
            return array[offset].floatValue
        }
    }

    private static func halfToFloat(_ bits: UInt16) -> Float {
        let sign: UInt32 = UInt32(bits & 0x8000) << 16
        let exponent = Int((bits >> 10) & 0x1F)
        let fraction = UInt32(bits & 0x3FF)
        if exponent == 0 {
            if fraction == 0 { return Float(bitPattern: sign) }
            let value = Float(fraction) * Float(sign: .plus, exponent: -24, significand: 1)
            return sign == 0 ? value : -value
        }
        if exponent == 31 { return Float(bitPattern: sign | 0x7F80_0000 | (fraction << 13)) }
        return Float(bitPattern: sign | UInt32(exponent + 112) << 23 | (fraction << 13))
    }

    private func noteFailure(_ error: Error) {
        lock.lock()
        let first = !loggedFailure
        loggedFailure = true
        lock.unlock()
        if first { AppLogger.shared.log("❌ 🧠 [NER] Model chạy lỗi (bỏ qua các khúc lỗi): \(error.localizedDescription)") }
    }
}
