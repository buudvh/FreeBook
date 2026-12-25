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

    public init(id: UUID = UUID(), title: String, detail: String = "", status: Status = .running) {
        self.id = id
        self.title = title
        self.detail = detail
        self.status = status
    }
}
