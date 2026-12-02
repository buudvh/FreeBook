import SwiftUI

/// Ba mức màu của chip rule ở màn Check rule. Màu nằm ở tầng **View** — `QuickTranslationRuleTrace`
/// ở tầng Models nên không được biết `Color`.
///
/// Quy ước do chủ dự án chốt: rule **thắng** chữ + viền xanh **đậm** kèm dấu ✓ **sau chữ**; rule
/// **tranh chấp** xanh **nhạt**; rule **bị tắt** xanh **xám**. Ba mức cùng một tông để đọc được là
/// "cùng một loại thông tin, khác mức hiệu lực".
enum ReaderRuleChipStyle {
    case winner
    case conflicting
    case disabled

    init(status: QuickTranslationRuleTrace.Status) {
        switch status {
        case .applied:
            self = .winner
        case .lostOverlap:
            self = .conflicting
        case .disabledGlobally, .disabledForChapterTitles, .disabledForBook, .tokenDisabled, .tooComplex:
            self = .disabled
        }
    }

    var textColor: Color {
        switch self {
        case .winner: return Color.white
        case .conflicting: return Color.white.opacity(0.65)
        case .disabled: return Color(red: 0.75, green: 0.75, blue: 0.75)
        }
    }

    var textWeight: Font.Weight {
        switch self {
        case .winner: return .bold
        case .conflicting: return .regular
        case .disabled: return .regular
        }
    }

    var borderColor: Color {
        switch self {
        case .winner: return Color.white.opacity(0.95)
        case .conflicting: return Color.white.opacity(0.35)
        case .disabled: return Color.gray.opacity(0.45)
        }
    }

    var borderWidth: CGFloat {
        self == .winner ? 1.5 : 1.0
    }

    /// Dấu gắn **sau** chữ của chip. Chỉ rule thắng có dấu.
    var trailingMark: String? {
        self == .winner ? "✓" : nil
    }

    // MARK: - Dòng nghĩa rule kiểu A (1.3.1208): ô phạm vi + trạng thái ngắn cuối dòng

    /// Chữ trong ô phạm vi: R riêng truyện · C chung · T tên chương.
    static func scopeLetter(_ scope: QuickTranslationRuleScope) -> String {
        switch scope {
        case .book: return "R"
        case .global: return "C"
        case .chapterTitle: return "T"
        }
    }

    /// Màu ô phạm vi — R / C trùng badge của chip nghĩa (`SuggestionChip.Scope`), T tím.
    static func scopeColor(_ scope: QuickTranslationRuleScope) -> Color {
        switch scope {
        case .book: return SuggestionChip.Scope.book.badgeBackground
        case .global: return Color(white: 0.32)
        case .chapterTitle: return Color(red: 0.5, green: 0.47, blue: 0.87)
        }
    }

    /// Trạng thái thật ngắn cuối dòng nghĩa rule ("thua #496" — số dòng của rule thắng).
    static func shortLabel(for status: QuickTranslationRuleTrace.Status) -> String {
        switch status {
        case .applied: return "áp dụng"
        case .lostOverlap(let line): return "thua #\(line)"
        case .disabledGlobally, .disabledForChapterTitles, .disabledForBook: return "tắt"
        case .tokenDisabled: return "token tắt"
        case .tooComplex: return "quá phức tạp"
        }
    }

    /// Màu trạng thái ngắn: áp dụng = màu nhấn, thua / quá phức tạp = cam, tắt = xám.
    static func statusColor(for status: QuickTranslationRuleTrace.Status) -> Color {
        switch status {
        case .applied: return .accentColor
        case .lostOverlap, .tooComplex: return .orange
        case .disabledGlobally, .disabledForChapterTitles, .disabledForBook, .tokenDisabled: return .secondary
        }
    }

    /// Nhãn trạng thái đầy đủ (dòng nghĩa rule cũ, trợ năng, hộp thao tác).
    static func label(for status: QuickTranslationRuleTrace.Status) -> String {
        switch status {
        case .applied: return "đang áp dụng"
        case .lostOverlap(let line): return "thua dòng \(line)"
        case .disabledGlobally: return "tắt ở bộ chung"
        case .disabledForChapterTitles: return "tắt ở bộ tên chương"
        case .disabledForBook: return "tắt cho truyện này"
        case .tokenDisabled: return "token đang tắt"
        case .tooComplex: return "rule quá phức tạp"
        }
    }
}
