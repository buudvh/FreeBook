import Foundation

/// Trí nhớ dài hạn của AI về một cuốn truyện: danh sách mục ghi nhớ có dẫn chứng (`BookAIMemoryEntry`).
///
/// File của bản cũ có ba ô chữ tự do (`characterContext`, `plotSummary`, `notes`) ⇒ `migratingLegacyText` chuyển sang mục
/// "Ghi chú", không mất chữ người dùng đã viết.
public struct BookAIMemory: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let bookId: String
    public var entries: [BookAIMemoryEntry]
    public var updatedAt: Date
    /// Ba ô chữ của bản cũ, chỉ đọc: (tên mục, nội dung).
    private var legacyTexts: [LegacyText] = []

    private struct LegacyText: Equatable, Sendable {
        let subject: String
        let text: String
    }

    public init(id: UUID = UUID(), bookId: String, entries: [BookAIMemoryEntry] = [], updatedAt: Date = Date()) {
        self.id = id
        self.bookId = bookId
        self.entries = entries
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, bookId, entries, updatedAt, characterContext, plotSummary, notes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        bookId = try container.decodeIfPresent(String.self, forKey: .bookId) ?? ""
        entries = try container.decodeIfPresent([BookAIMemoryEntry].self, forKey: .entries) ?? []
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        let fields: [(CodingKeys, String)] = [
            (.characterContext, "Bối cảnh & Nhân vật"), (.plotSummary, "Diễn biến cốt truyện"), (.notes, "Ghi chú riêng")
        ]
        legacyTexts = try fields.compactMap { key, subject in
            let text = (try container.decodeIfPresent(String.self, forKey: key) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : LegacyText(subject: subject, text: text)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(bookId, forKey: .bookId)
        try container.encode(entries, forKey: .entries)
        try container.encode(updatedAt, forKey: .updatedAt)
    }

    /// Bản đã chuyển ba ô chữ cũ thành mục "Ghi chú"; `nil` khi không có gì để chuyển.
    func migratingLegacyText() -> BookAIMemory? {
        guard !legacyTexts.isEmpty else { return nil }
        var migrated = self
        migrated.legacyTexts = []
        migrated.entries += legacyTexts.map { BookAIMemoryEntry(kind: .note, subject: $0.subject, text: $0.text) }
        return migrated
    }

    private static let maxContextLength = 12_000

    /// Trí nhớ đưa vào system prompt. Mục của chương **sau** chỗ đang đọc bị bỏ (đọc lại từ đầu thì không bị lộ). Quá dài
    /// thì giữ các mục mới nhất.
    public func contextText(throughChapterIndex current: Int) -> String {
        var lines: [String] = []
        var length = 0
        for entry in entries.reversed() where (entry.chapterIndex ?? 0) <= current {
            let source = entry.chapterIndex.map { " (chương \($0 + 1))" } ?? ""
            let subject = entry.subject.isEmpty ? "" : "\(entry.subject): "
            let line = "- [\(entry.kind.title)] \(subject)\(entry.text)\(source)"
            length += line.count
            guard length <= Self.maxContextLength else { break }
            lines.append(line)
        }
        guard !lines.isEmpty else { return "" }
        return "\n\n[Trí nhớ về truyện]:\n" + lines.reversed().joined(separator: "\n")
    }
}
