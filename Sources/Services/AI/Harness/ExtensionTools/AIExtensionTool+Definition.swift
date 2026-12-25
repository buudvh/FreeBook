import Foundation

/// Khai báo công cụ gửi kèm mỗi lần gọi AI.
extension AIExtensionTool {
    /// Xin phần tiếp theo của kết quả dài; app tự xử lý, script không thấy.
    static let partKey = "result_part"

    var definition: OpenAIChatRequest.Tool {
        var properties: [String: AIJSONValue] = [
            Self.partKey: AIBookToolbox.integer("Phần thứ mấy của kết quả dài, từ 1; gọi lại với cùng tham số")
        ]
        for input in inputs { properties[input.key] = Self.schema(input) }
        let note = sends ? " Người đọc phải đồng ý trước mỗi lần chạy." : ""
        return OpenAIChatRequest.Tool(function: .init(
            name: functionName,
            description: "[\(extensionName)] \(description)\(note)",
            parameters: .object([
                "type": .string("object"),
                "properties": .object(properties),
                "required": .array(inputs.filter(\.isRequired).map { .string($0.key) })
            ])
        ))
    }

    private static func schema(_ input: AIExtensionToolInput) -> AIJSONValue {
        var schema: [String: AIJSONValue] = ["description": .string(String(input.description.prefix(200)))]
        switch input.kind {
        case .string:
            schema["type"] = .string("string")
        case .result:
            schema["type"] = .string("string")
            schema["description"] = .string("\(input.description) (id của một kết quả đã tìm được)")
        case .number:
            schema["type"] = .string("number")
        case .boolean:
            schema["type"] = .string("boolean")
        case .choice:
            schema["type"] = .string("string")
            schema["enum"] = .array(input.values.map(AIJSONValue.string))
        case .list:
            schema["type"] = .string("array")
            schema["items"] = .object(["type": .string("string")])
        }
        return .object(schema)
    }
}
