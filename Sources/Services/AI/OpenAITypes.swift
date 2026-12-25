import Foundation

/// Request gửi tới OpenAI /chat/completions.
public struct OpenAIChatRequest: Codable, Sendable {
    /// Một tin trong hội thoại, dùng chung cho mọi provider. Các trường công cụ chỉ có ở lượt AI gọi công cụ; `nil` thì
    /// không xuất hiện trong JSON.
    public struct Message: Codable, Sendable {
        public let role: String
        public let content: String?
        public let tool_calls: [ToolCall]?
        /// Tin `role == "tool"`: trả lời cho lời gọi nào.
        public let tool_call_id: String?
        /// Phần suy nghĩ mà vài API (DeepSeek) bắt gửi lại trong lượt gọi công cụ.
        public let reasoning_content: String?
        /// Khối nội dung nguyên vẹn của Claude — `AnthropicClient` gửi lại thay cho `content`, không nằm trong JSON kiểu OpenAI.
        public var anthropicBlocks: [AIJSONValue]? = nil

        enum CodingKeys: String, CodingKey {
            case role, content, tool_calls, tool_call_id, reasoning_content
        }

        public init(
            role: String,
            content: String?,
            tool_calls: [ToolCall]? = nil,
            tool_call_id: String? = nil,
            reasoning_content: String? = nil,
            anthropicBlocks: [AIJSONValue]? = nil
        ) {
            self.role = role
            self.content = content
            self.tool_calls = tool_calls
            self.tool_call_id = tool_call_id
            self.reasoning_content = reasoning_content
            self.anthropicBlocks = anthropicBlocks
        }
    }

    public struct Tool: Codable, Sendable {
        public struct FunctionDefinition: Codable, Sendable {
            public let name: String
            public let description: String
            public let parameters: AIJSONValue

            public init(name: String, description: String, parameters: AIJSONValue) {
                self.name = name
                self.description = description
                self.parameters = parameters
            }
        }

        public let type: String
        public let function: FunctionDefinition

        public init(type: String = "function", function: FunctionDefinition) {
            self.type = type
            self.function = function
        }
    }

    /// DTO biểu diễn Tool Call trả về từ model.
    public struct ToolCall: Codable, Sendable, Equatable {
        public struct FunctionCall: Codable, Sendable, Equatable {
            public let name: String
            public let arguments: String
        }

        public let id: String?
        public let type: String?
        public let function: FunctionCall
        /// Dữ liệu riêng của provider (chữ ký suy nghĩ của Gemini) — phải gửi lại nguyên vẹn.
        public let extra_content: AIJSONValue?

        public init(id: String?, type: String? = "function", function: FunctionCall, extra_content: AIJSONValue? = nil) {
            self.id = id
            self.type = type
            self.function = function
            self.extra_content = extra_content
        }
    }

    public let model: String
    public let messages: [Message]
    public let temperature: Double?
    public let stream: Bool?
    public let tools: [Tool]?

    public init(
        model: String,
        messages: [Message],
        temperature: Double? = nil,
        stream: Bool? = nil,
        tools: [Tool]? = nil
    ) {
        self.model = model
        self.messages = messages
        self.temperature = temperature
        self.stream = stream
        self.tools = tools
    }
}
