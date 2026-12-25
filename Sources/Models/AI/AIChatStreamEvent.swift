import Foundation

/// Một sự kiện của luồng trả lời: chữ mới, lý do dừng, hoặc lời gọi công cụ.
public enum AIChatStreamEvent: Sendable {
    /// Vì sao provider ngừng viết.
    public enum StopReason: Sendable, Equatable {
        case completed
        /// Chạm giới hạn độ dài câu trả lời ⇒ câu trả lời bị cắt.
        case truncated
        case toolCalls
    }

    case text(String)
    /// Model muốn gọi công cụ: tin trợ lý phải gửi lại **nguyên vẹn** kèm kết quả (`tool_calls` luôn khác rỗng).
    case toolTurn(OpenAIChatRequest.Message)
    case finished(StopReason)
}
