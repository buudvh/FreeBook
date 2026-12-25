import Foundation

/// Một sự kiện của lượt trả lời mà khung chat cần biết (đã giấu các vòng gọi công cụ bên trong).
public enum AIAgentEvent: Sendable {
    case text(String)
    /// Bước tra cứu mới, hoặc bản cập nhật của bước cùng `id`.
    case step(AIToolStep)
    /// Đề xuất sửa dữ liệu: chờ duyệt, hoặc đã chạy khi ở chế độ Bypass.
    case action(AIHarnessAction)
    case finished(truncated: Bool)
}
