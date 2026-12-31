import SwiftUI

/// Một gợi ý phiên âm ở màn thêm/sửa mục từ điển TTS.
///
/// Trước đây danh sách gợi ý là `[String]` trơn và được dựng bằng **đường khác** với lúc đọc thật:
/// nó gọi `EnglishTransliterator` (bộ luật chính tả) trong khi pipeline gọi
/// `EnglishPhonemeTransliterator` (espeak IPA), và gọi `transliterateRomaji` **vô điều kiện** thay vì
/// qua cổng `ForeignScriptClassifier`. Kết quả: với gần như mọi từ tiếng Anh, chip gợi ý khác hẳn chuỗi
/// mà TTS thực đọc. Type này gom cả nguồn gốc để hiện badge và để đường dựng gợi ý đi đúng thứ tự của
/// `TextPreprocessor.transliterateToken`.
///
/// Nguồn "từ điển" **tách làm hai** theo engine (1.3.462): `nghiTTSLibrary` (badge `NGI`) và
/// `vieNeuLibrary` (badge `VIE`). Trước đó chỉ có một case `library` (badge `TĐ`) vì màn thêm phiên âm
/// chỉ tra từ điển **của đích**; nay tra **cả hai** nên phải nói rõ chip đến từ đâu — hai từ điển độc
/// lập, cùng một cách đọc vẫn là **hai** chip khác nhau (người dùng chốt 2026-10-01).
public struct TTSPhoneticSuggestion: Identifiable, Hashable, Sendable {
    public enum Origin: String, Sendable {
        /// Lấy từ từ điển phiên âm của **NghiTTS** (`non-vietnamese-words.plist`).
        case nghiTTSLibrary
        /// Lấy từ từ điển phiên âm của **VieNeu-TTS** (`phien-am-tieng-nhat.plist`).
        case vieNeuLibrary
        /// Lấy từ từ điển phiên âm của **vtts** (`phien-am-vtts.plist`, 1.3.1041).
        case vttsLibrary
        /// Lấy từ từ điển phiên âm của **ViPocket** (`phien-am-vipocket.plist`).
        case viPocketLibrary
        /// Lấy từ từ điển phiên âm của **VietTiny** (`phien-am-viettiny.plist`).
        case vietTinyLibrary
        /// Lấy từ từ điển phiên âm của **DongLao** (`phien-am-donglao.plist`).
        case dongLaoLibrary
        /// Lấy từ từ điển phiên âm riêng của **Siri / một TTS tiện ích** (`phien-am-trinh-doc.plist`, 1.3.1212) —
        /// trình đọc nào ở `TTSPhoneticSuggestion.tool`, badge / tên ở `toolBadge` / `toolName`.
        case toolLibrary
        /// Đường tiếng Nhật (`JapaneseTransliterator`).
        case japanese
        /// Đường tiếng Anh qua espeak IPA (`EnglishPhonemeTransliterator`, nguồn `.espeak`).
        case englishIPA
        /// Đường tiếng Anh rơi về bộ luật chính tả (espeak tắt hoặc không cho IPA).
        case englishRule

        public var badge: String {
            switch self {
            case .nghiTTSLibrary: return "NGI"
            case .vieNeuLibrary: return "VIE"
            case .vttsLibrary: return "VTT"
            case .viPocketLibrary: return "VIP"
            case .vietTinyLibrary: return "VTN"
            case .dongLaoLibrary: return "DLA"
            case .toolLibrary: return "TTS"
            case .japanese: return "JP"
            case .englishIPA, .englishRule: return "EN"
            }
        }

        /// `true` khi chip trỏ tới một mục **thật** trong từ điển — chỉ nhóm này mới nhấn-giữ-để-xoá được.
        /// Chip JP/EN là kết quả phiên âm tự động, không nằm trong từ điển nào nên không có gì để xoá.
        public var isDictionaryEntry: Bool {
            switch self {
            case .nghiTTSLibrary, .vieNeuLibrary, .vttsLibrary, .viPocketLibrary, .vietTinyLibrary, .dongLaoLibrary, .toolLibrary: return true
            case .japanese, .englishIPA, .englishRule: return false
            }
        }

        /// Ghi chú ngắn cho VoiceOver và tooltip — nói rõ *vì sao* có gợi ý này.
        public var explanation: String {
            switch self {
            case .nghiTTSLibrary: return "Đã có trong từ điển phiên âm NghiTTS"
            case .vieNeuLibrary: return "Đã có trong từ điển phiên âm VieNeu-TTS"
            case .vttsLibrary: return "Đã có trong từ điển phiên âm vtts"
            case .viPocketLibrary: return "Đã có trong từ điển phiên âm ViPocket"
            case .vietTinyLibrary: return "Đã có trong từ điển phiên âm VietTiny"
            case .dongLaoLibrary: return "Đã có trong từ điển phiên âm DongLao"
            case .toolLibrary: return "Đã có trong từ điển phiên âm của trình đọc"
            case .japanese: return "Đọc theo âm tiết tiếng Nhật"
            case .englishIPA: return "Đọc theo IPA của espeak, giống lúc TTS đọc thật"
            case .englishRule: return "Đọc theo bộ luật chính tả (espeak không cho IPA)"
            }
        }

        /// Màu badge. **Cố ý** để tất cả `.white`, không theo màu nhấn người dùng chọn (`AppAccentColor`): badge giữ
        /// một màu trung tính (đặt từ thời màu nhấn còn là trắng, sau bẫy "nút rỗng" ở 1.3.447). Hai chip thư viện
        /// phân biệt nhau bằng **chữ** `NGI` / `VIE`, đúng yêu cầu người dùng.
        public var tint: Color {
            switch self {
            case .nghiTTSLibrary, .vieNeuLibrary, .vttsLibrary, .viPocketLibrary, .vietTinyLibrary, .dongLaoLibrary, .toolLibrary, .japanese, .englishIPA, .englishRule: return .white
            }
        }
    }

    public let text: String
    public let origin: Origin
    /// Chip này có phải nguồn **đáng tin** không. Với hai chip thư viện thì **cả hai** đều `true` (người
    /// dùng chốt 2026-10-01: cả hai đều là "đã có trong từ điển", không phân biệt hơn kém). Chip JP/EN chỉ
    /// `true` khi **không** từ điển nào khớp — vì lúc đó chúng mới là thứ pipeline thật sự chọn.
    public let isPipelineChoice: Bool
    /// Chỉ với `.toolLibrary`: `tool` của trình đọc (`system` / `packageId`), tên hiển thị và badge ngắn ("SIR",
    /// ba chữ đầu tên tiện ích) — điền ở tầng service vì model không tra được tên tiện ích.
    public let tool: String?
    public let toolName: String?
    public let toolBadge: String?

    public var id: String { origin.rawValue + "|" + (tool ?? "") + "|" + text }

    /// Badge của chip: badge riêng của trình đọc với `.toolLibrary`, còn lại theo nguồn.
    public var badge: String { toolBadge ?? origin.badge }

    /// Câu cho VoiceOver: với `.toolLibrary` nói rõ trình đọc nào.
    public var explanation: String {
        guard origin == .toolLibrary, let toolName else { return origin.explanation }
        return "Đã có trong từ điển phiên âm \(toolName)"
    }

    public init(
        text: String,
        origin: Origin,
        isPipelineChoice: Bool,
        tool: String? = nil,
        toolName: String? = nil,
        toolBadge: String? = nil
    ) {
        self.text = text
        self.origin = origin
        self.isPipelineChoice = isPipelineChoice
        self.tool = tool
        self.toolName = toolName
        self.toolBadge = toolBadge
    }
}
