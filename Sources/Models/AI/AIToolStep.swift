import Foundation

/// Một bước tra cứu AI đã làm trên máy trong lúc trả lời ("Đọc chương 23") — hiện trực tiếp phía trên câu trả lời.
public struct AIToolStep: Identifiable, Codable, Sendable, Equatable {
    public enum Status: String, Codable, Sendable {
        case running
        case done
        case failed
    }

    public let id: UUID
    public let title: String
    public var detail: String
    public var status: Status
    /// Kết quả tìm bằng tiện ích của bước này, để bấm mở về sau. Optional để đọc được lịch sử cũ.
    public var items: [AISourceItem]?
    /// Link web, ảnh, bảng, thẻ xác minh của công cụ tiện ích. Optional để đọc được lịch sử cũ.
    public var toolOutput: AIExtensionToolOutput?

    public init(id: UUID = UUID(), title: String, detail: String = "", status: Status = .running) {
        self.id = id
        self.title = title
        self.detail = detail
        self.status = status
    }
}
