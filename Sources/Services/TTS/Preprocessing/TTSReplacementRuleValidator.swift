import Foundation

/// Kiểm tra một luật thay thế TTS theo luật token (1.3.920) — nguồn **duy nhất** cho mục "Kiểm tra" của sheet
/// Sửa ở Cài đặt, sheet "Thêm thay thế TTS" của Reader và huy hiệu trên hàng danh sách.
///
/// - **Lỗi** (chặn Lưu; luật đã lưu thì `TTSReplacementPlan` bỏ qua): mẫu rỗng; mẫu có khoảng trắng ở đầu / cuối. Từ
///   1.3.1213 mẫu **nhiều token** (cụm có khoảng trắng / dấu ở giữa) là luật hợp lệ — trước đó là lỗi "không phải 1 token".
/// - **Cảnh báo** (vẫn Lưu được): trùng mẫu với luật khác cùng tầng; chuỗi thay thế giống hệt mẫu.
///
/// Token hiểu theo `TTSReplacementTokenizer` — cùng một hàm với lúc đọc, nên "ở đây xanh" là "lúc đọc có chạy".
enum TTSReplacementRuleValidator {
    enum Severity: Int, Comparable, Sendable {
        case error = 0
        case warning = 1

        static func < (lhs: Severity, rhs: Severity) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    enum Code: String, Sendable {
        case emptyPattern = "EMPTY_PATTERN"
        case edgeWhitespace = "EDGE_WHITESPACE"
        case duplicatePattern = "DUPLICATE_PATTERN"
        case noOp = "NO_OP"

        var severity: Severity {
            switch self {
            case .emptyPattern, .edgeWhitespace: return .error
            case .duplicatePattern, .noOp: return .warning
            }
        }

        /// Nhãn ngắn cho huy hiệu và dòng Kiểm tra.
        var label: String {
            switch self {
            case .emptyPattern: return "MẪU RỖNG"
            case .edgeWhitespace: return "KHOẢNG TRẮNG ĐẦU / CUỐI"
            case .duplicatePattern: return "TRÙNG MẪU"
            case .noOp: return "KHÔNG ĐỔI GÌ"
            }
        }
    }

    struct Issue: Equatable, Sendable {
        let code: Code
        let message: String

        var severity: Severity { code.severity }
    }

    /// - Parameters:
    ///   - siblings: luật **cùng tầng** để xét trùng mẫu; truyền `[]` khi nơi gọi đã tự hiện luật trùng (chip R/C
    ///     của sheet Reader).
    ///   - excludingId: luật đang sửa — không tự coi là trùng với chính nó.
    static func issues(
        pattern: String,
        replacement: String,
        siblings: [TTSReplacementRule] = [],
        excludingId: UUID? = nil
    ) -> [Issue] {
        guard !pattern.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return [Issue(code: .emptyPattern, message: "Nhập từ, cụm từ hoặc ký hiệu cần thay.")]
        }
        var result: [Issue] = []
        if pattern.first?.isWhitespace == true || pattern.last?.isWhitespace == true {
            result.append(Issue(
                code: .edgeWhitespace,
                message: "Mẫu có khoảng trắng / xuống dòng ở đầu hoặc cuối — bỏ đi thì luật mới chạy."
            ))
        }
        if siblings.contains(where: { $0.id != excludingId && $0.matchKey == TTSReplacementRule.matchKey(for: pattern) }) {
            result.append(Issue(code: .duplicatePattern, message: "Tầng này đã có luật cùng mẫu — Lưu sẽ đè luật đó."))
        }
        if replacement == pattern {
            result.append(Issue(code: .noOp, message: "Chuỗi thay thế giống hệt mẫu — luật không đổi gì."))
        }
        return result
    }

    /// Lỗi + cảnh báo của một luật **đã lưu**, xét trùng mẫu trong chính tầng của nó.
    static func issues(for rule: TTSReplacementRule, in layer: [TTSReplacementRule]) -> [Issue] {
        issues(pattern: rule.pattern, replacement: rule.replacement, siblings: layer, excludingId: rule.id)
    }

    /// Câu mô tả cho mẫu hợp lệ (dòng xanh của mục Kiểm tra); `nil` khi mẫu không chạy được.
    static func validDescription(for pattern: String) -> String? {
        if let token = TTSReplacementTokenizer.singleToken(pattern) {
            switch token.kind {
            case .word:
                return "Luật chữ — thay khi cả từ trùng đúng mẫu (không phân biệt hoa thường)."
            case .symbol:
                return "Luật ký hiệu — thay trong dãy ký hiệu, chạy sau luật chữ, mẫu dài hơn được ưu tiên."
            case .space:
                return nil
            }
        }
        let tokens = TTSReplacementTokenizer.tokens(in: pattern)
        guard tokens.count > 1, tokens.first?.kind != .space, tokens.last?.kind != .space else { return nil }
        return "Luật cụm — thay khi các từ / dấu liên tiếp trùng đúng mẫu, trọn từ (không phân biệt hoa thường, nhiều khoảng trắng coi như một). Chạy trước luật chữ và luật ký hiệu; cụm dài hơn được ưu tiên."
    }
}
