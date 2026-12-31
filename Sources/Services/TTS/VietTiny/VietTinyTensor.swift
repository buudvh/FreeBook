import Foundation
import OnnxRuntimeBindings

/// Dựng/đọc tensor ORT cho `VietTinyEngine` — tách file để engine dưới trần 400 dòng.
/// `ORTValue(tensorData:)` bọc `NSMutableData` mà không chép: buffer phải sống tới hết
/// `session.run`, nên mỗi tensor đi kèm `Box` giữ buffer; người gọi giữ mảng Box tới sau run
/// (khuôn `_ = inputBuffer` của `ViPocketEngine`, ở đây gom một chỗ cho 16 đầu vào).
enum VietTinyTensor {
    struct Box {
        let value: ORTValue
        let buffer: NSMutableData
    }

    static func int64(_ values: [Int64], shape: [Int]) throws -> Box {
        let data = values.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Int64>.size)
        }
        let buffer = NSMutableData(data: data)
        let value = try ORTValue(
            tensorData: buffer, elementType: .int64,
            shape: shape.map { NSNumber(value: $0) }
        )
        return Box(value: value, buffer: buffer)
    }

    static func float(_ values: [Float], shape: [Int]) throws -> Box {
        let data = values.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        let buffer = NSMutableData(data: data)
        let value = try ORTValue(
            tensorData: buffer, elementType: .float,
            shape: shape.map { NSNumber(value: $0) }
        )
        return Box(value: value, buffer: buffer)
    }

    /// Tensor 0 toàn phần cho state khởi tạo của model chính.
    static func zeros(shape: [Int], isInt64: Bool) throws -> Box {
        let count = shape.reduce(1, *)
        if isInt64 {
            return try int64([Int64](repeating: 0, count: count), shape: shape)
        }
        return try float([Float](repeating: 0, count: count), shape: shape)
    }

    /// Đọc toàn bộ float32 của một đầu ra.
    static func floats(of value: ORTValue) throws -> [Float] {
        let data = try value.tensorData() as Data
        let count = data.count / MemoryLayout<Float>.size
        var values = [Float](repeating: 0, count: count)
        _ = values.withUnsafeMutableBytes { data.copyBytes(to: $0) }
        return values
    }

    /// Shape của một đầu ra (letters: `[1, u, 62]`); rỗng khi ORT không cho biết.
    static func shape(of value: ORTValue) -> [Int] {
        guard let info = try? value.tensorTypeAndShapeInfo() else { return [] }
        return info.shape.map { $0.intValue }
    }
}
