import Foundation

/// Request gửi tới Anthropic Messages API (`/v1/messages`).
public struct AnthropicMessageRequest: Codable, Sendable {
    /// Nội dung của một tin: chữ thường, hoặc danh sách khối (lượt có công cụ).
    public enum Content: Codable, Sendable, Equatable {
        case text(String)
        case blocks([AIJSONValue])

        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let text = try? container.decode(String.self) {
                self = .text(text)
            } else {
                self = .blocks(try container.decode([AIJSONValue].self))
            }
        }

        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            switch self {
            case .text(let text): try container.encode(text)
            case .blocks(let blocks): try container.encode(blocks)
            }
        }

        /// Dạng khối của nội dung — để gộp hai tin cùng vai.
        var asBlocks: [AIJSONValue] {
            switch self {
            case .text(let text): return [.object(["type": .string("text"), "text": .string(text)])]
            case .blocks(let blocks): return blocks
            }
        }
    }

    public struct Message: Codable, Sendable, Equatable {
        public let role: String
        public let content: Content

        public init(role: String, content: Content) {
            self.role = role
            self.content = content
        }
    }

    /// Công cụ model được gọi (`input_schema` là JSON Schema).
    public struct Tool: Codable, Sendable {
        public let name: String
        public let description: String
        public let input_schema: AIJSONValue
    }

    /// DTO phản hồi non-streaming từ Anthropic Messages API.
    public struct Response: Codable, Sendable {
        public struct ContentBlock: Codable, Sendable {
            public let type: String?
            public let text: String?

            public init(type: String?, text: String?) {
                self.type = type
                self.text = text
            }
        }

        public let id: String?
        public let type: String?
        public let role: String?
        public let content: [ContentBlock]?

        public init(id: String?, type: String?, role: String?, content: [ContentBlock]?) {
            self.id = id
            self.type = type
            self.role = role
            self.content = content
        }
    }

    public let model: String
    public let system: String?
    public let messages: [Message]
    public let tools: [Tool]?
    public let max_tokens: Int
    public let temperature: Double?
    public let stream: Bool?

    public init(
        model: String,
        system: String? = nil,
        messages: [Message],
        tools: [Tool]? = nil,
        max_tokens: Int = 4096,
        temperature: Double? = nil,
        stream: Bool? = nil
    ) {
        self.model = model
        self.system = system
        self.messages = messages
        self.tools = tools
        self.max_tokens = max_tokens
        self.temperature = temperature
        self.stream = stream
    }

    /// Bản sao không kèm `temperature` (khoá bị bỏ khỏi JSON) — gửi lại khi model từ chối tham số này (1.3.1219).
    public func droppingTemperature() -> AnthropicMessageRequest {
        copy(max_tokens: max_tokens, temperature: nil)
    }

    /// Bản sao với giới hạn độ dài khác — gửi lại khi model có trần thấp hơn mức app xin.
    public func limitingOutput(to limit: Int) -> AnthropicMessageRequest {
        copy(max_tokens: limit, temperature: temperature)
    }

    private func copy(max_tokens: Int, temperature: Double?) -> AnthropicMessageRequest {
        AnthropicMessageRequest(
            model: model,
            system: system,
            messages: messages,
            tools: tools,
            max_tokens: max_tokens,
            temperature: temperature,
            stream: stream
        )
    }
}

public typealias AnthropicMessageResponse = AnthropicMessageRequest.Response
