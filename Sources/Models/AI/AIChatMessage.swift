import Foundation

/// Một tin nhắn trong phiên trò chuyện AI.
public struct AIChatMessage: Identifiable, Codable, Sendable, Equatable {
    /// Vai trò của người gửi trong cuộc trò chuyện AI.
    public enum Role: String, Codable, Sendable {
        case user
        case assistant
        case system
        case tool
    }

    /// Câu trả lời không trọn vẹn — hiện dòng báo kèm nút dưới tin.
    public enum Notice: String, Codable, Sendable {
        /// Bị cắt vì chạm giới hạn độ dài ⇒ nút "Viết tiếp".
        case truncated
        /// Đứt mạng / lỗi giữa chừng, phần đã nhận giữ nguyên ⇒ nút "Trả lời lại".
        case interrupted
    }

    /// Lệnh nhanh sinh ra tin này (`AIQuickCommand`) — quyết định hàng nút dưới tin.
    public enum QuickCommandKind: String, Codable, Sendable {
        case translate
        case find
        case names
    }

    public let id: UUID
    public let role: Role
    public var content: String
    public let timestamp: Date
    public var isStreaming: Bool
    public var harnessActions: [AIHarnessAction]?
    public var extractedNames: [AIExtractedName]?
    /// Khoá (vế trái `từ=nghĩa` đã trim) người dùng **gạch** ở sheet "Duyệt tên riêng & VP" của tin này: hàng hiện gạch
    /// ngang, không chọn được, nút ↶ Hoàn tác. Dòng trong `content` **giữ nguyên** (anh Bửu 2026-11-27: xoá nhầm không
    /// mất chữ). Optional + Codable tổng hợp ⇒ lịch sử cũ không có trường này vẫn đọc được (`nil` = chưa gạch gì).
    public var struckNameKeys: [String]?
    /// Optional như `struckNameKeys` để đọc được lịch sử cũ.
    public var notice: Notice?
    /// Tin là kết quả lệnh nhanh chạy trên máy (không gọi AI). Optional như `struckNameKeys`.
    public var quickCommand: QuickCommandKind?
    /// Các bước AI tra cứu trên máy khi trả lời. Optional như `struckNameKeys`.
    public var toolSteps: [AIToolStep]?

    public init(
        id: UUID = UUID(),
        role: Role,
        content: String,
        timestamp: Date = Date(),
        isStreaming: Bool = false,
        harnessActions: [AIHarnessAction]? = nil,
        extractedNames: [AIExtractedName]? = nil,
        struckNameKeys: [String]? = nil,
        notice: Notice? = nil,
        quickCommand: QuickCommandKind? = nil,
        toolSteps: [AIToolStep]? = nil
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.timestamp = timestamp
        self.isStreaming = isStreaming
        self.harnessActions = harnessActions
        self.extractedNames = extractedNames
        self.struckNameKeys = struckNameKeys
        self.notice = notice
        self.quickCommand = quickCommand
        self.toolSteps = toolSteps
    }
}
