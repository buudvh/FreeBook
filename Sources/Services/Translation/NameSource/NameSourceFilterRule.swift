import Foundation

/// Luật lọc dòng của bộ name lấy từ tiện ích (plan `2026-12-10-plan-name-extension.md` mục 3 N5, mục 6 bước 3) — chép
/// từ trang tham khảo `vietpharse-tools` (`get-name.js`), **bỏ** luật "Trùng VietPhrase chung" (anh Bửu: "bỏ nó đi, làm
/// theo lọc name đã có sẵn badge"), **thêm** "Không phải name" của Lọc name local.
///
/// Thứ tự `allCases` = thứ tự xét (luật đầu khớp thắng, mỗi dòng tối đa một lý do — như web) = thứ tự hàng ở sheet
/// "Luật lọc". `rawValue` ghi vào `AIExtractedName.autoFilterReason` (bộ name đã nhớ) và `UserDefaults` — đừng đổi.
enum NameSourceFilterRule: String, CaseIterable, Codable, Sendable {
    /// Không đúng dạng `Trung=Nghĩa` (đúng một `=`, không ở đầu). Luôn bật: dòng sai dạng không có khoá để lưu nên không
    /// thành hàng name — chỉ đếm vào số "loại" của bộ.
    case invalidFormat
    case noHan
    /// Khoá có ký tự ngoài chữ Hán và `·` `•` (khoảng trắng, số, Latin…).
    case strangeCharacters
    case singleHan
    case tooLong
    case meaningSameAsKey
    case meaningHasHan
    case meaningSpecialCharacters
    case meaningNotCapitalized
    case notAName

    /// Số chữ Hán tối đa của luật `tooLong` (web: "Hán > 6 ký tự").
    static let maxHanCount = 6

    /// Mặc định như web: tắt "ký tự lạ" và "quá 6 chữ Hán".
    var isEnabledByDefault: Bool {
        self != .strangeCharacters && self != .tooLong
    }

    /// Luật không tắt được (công tắc khoá bật ở sheet).
    var isLocked: Bool { self == .invalidFormat }

    /// Nhãn hàng ở sheet "Luật lọc".
    var title: String {
        switch self {
        case .invalidFormat: return "Sai dạng Trung=Nghĩa"
        case .noHan: return "Không có chữ Hán"
        case .strangeCharacters: return "Chứa ký tự lạ, số, Latin"
        case .singleHan: return "Chỉ 1 chữ Hán"
        case .tooLong: return "Quá \(Self.maxHanCount) chữ Hán"
        case .meaningSameAsKey: return "Nghĩa trùng chữ Hán"
        case .meaningHasHan: return "Nghĩa còn chữ Hán"
        case .meaningSpecialCharacters: return "Nghĩa có ký tự đặc biệt"
        case .meaningNotCapitalized: return "Nghĩa không viết hoa"
        case .notAName: return "Không phải name (Lọc name local)"
        }
    }

    /// Nhãn ngắn — chip lọc và chữ lý do cạnh hàng gạch ở màn duyệt.
    var shortTitle: String {
        switch self {
        case .invalidFormat: return "Sai dạng"
        case .strangeCharacters: return "Ký tự lạ"
        case .notAName: return "Không phải name"
        default: return title
        }
    }

    /// Lý do theo `rawValue` đã lưu; giá trị lạ (bản sau thêm luật) ⇒ `nil`.
    static func rule(rawValue: String?) -> NameSourceFilterRule? {
        rawValue.flatMap { NameSourceFilterRule(rawValue: $0) }
    }
}
