import Foundation

/// Hành động thao tác dữ liệu do AI Agent Harness đề xuất hoặc thực thi.
public struct AIHarnessAction: Identifiable, Codable, Sendable, Equatable {
    public enum ActionType: String, Codable, Sendable {
        case addCustomName
        case addVietPhraseEntry
        case addJunkFilter
        case deleteCustomEntry
        case addBookmark
        case saveMemory
        case downloadChapters
        /// Chạy một công cụ tiện ích có gửi thứ gì đó ra ngoài app.
        case runTool
    }

    public enum ActionStatus: String, Codable, Sendable {
        case pendingReview
        case approved
        case rejected
        case executed
        case failed
    }

    /// Khoá của `payload`: câu giải thích vì sao thẻ vẫn chờ duyệt dù đang ở Bypass.
    static let approvalNoteKey = "approvalNote"

    public let id: UUID
    public let type: ActionType
    public var title: String
    public var detail: String
    public var payload: [String: String]
    public var status: ActionStatus

    public init(
        id: UUID = UUID(),
        type: ActionType,
        title: String,
        detail: String,
        payload: [String: String],
        status: ActionStatus = .pendingReview
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.detail = detail
        self.payload = payload
        self.status = status
    }
}
