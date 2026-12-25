import Foundation

/// Một điều AI (hoặc người đọc) ghi nhớ về truyện. AI ghi thì luôn kèm câu trích đúng nguyên văn và chương có câu đó;
/// người đọc tự ghi thì hai phần này để trống.
public struct BookAIMemoryEntry: Identifiable, Codable, Sendable, Hashable {
    public enum Kind: String, Codable, Sendable, CaseIterable, Identifiable {
        case character
        case relation
        case mystery
        case note

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .character: return "Nhân vật"
            case .relation: return "Quan hệ"
            case .mystery: return "Bí ẩn"
            case .note: return "Ghi chú"
            }
        }

        /// Loại lạ (bản app mới hơn ghi) ⇒ coi là ghi chú, không làm hỏng cả file.
        public init(from decoder: Decoder) throws {
            let raw = try decoder.singleValueContainer().decode(String.self)
            self = Kind(rawValue: raw) ?? .note
        }
    }

    public let id: UUID
    public var kind: Kind
    /// Tên nhân vật, cặp nhân vật hoặc chủ đề.
    public var subject: String
    public var text: String
    /// Câu trích nguyên văn chữ gốc; rỗng = người đọc tự ghi.
    public var quote: String
    /// Chương có câu trích (chỉ số từ 0).
    public var chapterIndex: Int?
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        kind: Kind,
        subject: String,
        text: String,
        quote: String = "",
        chapterIndex: Int? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.kind = kind
        self.subject = subject
        self.text = text
        self.quote = quote
        self.chapterIndex = chapterIndex
        self.createdAt = createdAt
    }

    /// Cùng một điều đã ghi rồi (để AI không ghi lặp).
    public func isSameFact(as other: Self) -> Bool {
        kind == other.kind && subject.caseInsensitiveCompare(other.subject) == .orderedSame
            && (text.caseInsensitiveCompare(other.text) == .orderedSame || (!quote.isEmpty && quote == other.quote))
    }
}
