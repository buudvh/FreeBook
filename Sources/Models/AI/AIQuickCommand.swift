import Foundation

/// Lệnh nhanh gõ trong khung chat của Trợ lý AI: chạy trên máy bằng dữ liệu của app, không gọi AI, không cần API key
/// (anh Bửu duyệt mockup https://claude.ai/artifact/U9viMyBdByhESrX6iEvsWL khung 5, 6).
public enum AIQuickCommand: Equatable, Sendable {
    /// `/qt <chữ Hán>`: dịch bằng từ điển của app.
    case translate(String)
    /// `/find <tên Việt hoặc chữ Hán>`: tìm trong các chương đã tải.
    case find(String)
    /// `/names`: số mục từ điển riêng của truyện và các từ trùng khác nghĩa.
    case names

    /// Một dòng của bảng gợi ý khi gõ "/".
    public struct Suggestion: Identifiable, Sendable {
        public let keyword: String
        public let title: String
        public let detail: String
        /// Lệnh cần thêm chữ phía sau ⇒ chọn thì điền vào ô nhập; không cần ⇒ chạy luôn.
        public let needsArgument: Bool
        public var id: String { keyword }
    }

    public static let suggestions = [
        Suggestion(keyword: "/qt", title: "Dịch nhanh", detail: "Dịch câu chữ Hán bằng từ điển của app", needsArgument: true),
        Suggestion(keyword: "/find", title: "Tìm trong truyện", detail: "Tên Việt hoặc chữ Hán, trong chương đã tải", needsArgument: true),
        Suggestion(keyword: "/names", title: "Xem từ điển của truyện", detail: "Kèm các từ trùng nhưng khác nghĩa", needsArgument: false)
    ]

    public var kind: AIChatMessage.QuickCommandKind {
        switch self {
        case .translate: return .translate
        case .find: return .find
        case .names: return .names
        }
    }

    /// `nil` = không phải lệnh nhanh (gửi cho AI như câu thường).
    public init?(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let keyword = trimmed.prefix { !$0.isWhitespace }.lowercased()
        let argument = trimmed.dropFirst(keyword.count).trimmingCharacters(in: .whitespacesAndNewlines)
        switch keyword {
        case "/qt": self = .translate(argument)
        case "/find": self = .find(argument)
        case "/names": self = .names
        default: return nil
        }
    }

    /// Các lệnh khớp chữ đang gõ — rỗng khi không gõ lệnh hoặc đã gõ xong tên lệnh.
    public static func suggestions(for input: String) -> [Suggestion] {
        guard input.hasPrefix("/"), !input.contains(where: \.isWhitespace) else { return [] }
        return suggestions.filter { $0.keyword.hasPrefix(input.lowercased()) }
    }
}
