import SwiftUI

/// Trình đọc dùng sheet chọn giọng chung `TTSVoicePickerSheet` — mọi trình đọc **trừ VieNeu** (sheet riêng
/// `VieNeuVoicePickerSheet`). `id` = giá trị `TTSManager.tool` tương ứng.
enum TTSVoiceEngine: Hashable, Identifiable {
    case siri
    case nghi
    /// vtts Việt–Anh (2026-11-20): 2 giọng có sẵn trong app, không tải / xoá.
    case vtts
    /// ViPocket Việt–Anh: hai giọng v2, model tải về (~44,7 MB + sea_g2p.bin dùng chung).
    case vipocket
    /// VietTiny Việt–Anh: 24 giọng preset, một bundle tải về (~7,0 MB), không clone.
    case viettiny
    /// DongLao Việt–Anh: 40 giọng preset, model tải về (~42,4 MB) + giọng tải lười từng giọng.
    case donglao
    /// Tiện ích TTS — `packageId` là `tool` của trình đọc.
    case ext(packageId: String)

    /// `nil` cho VieNeu.
    init?(tool: String) {
        switch tool {
        case "vieneu": return nil
        case "system": self = .siri
        case "nghitts": self = .nghi
        case TTSManager.VttsSettings.tool: self = .vtts
        case TTSManager.ViPocketSettings.tool: self = .vipocket
        case TTSManager.VietTinySettings.tool: self = .viettiny
        case TTSManager.DongLaoSettings.tool: self = .donglao
        default: self = .ext(packageId: tool)
        }
    }

    var id: String {
        switch self {
        case .siri: return "system"
        case .nghi: return "nghitts"
        case .vtts: return TTSManager.VttsSettings.tool
        case .vipocket: return TTSManager.ViPocketSettings.tool
        case .viettiny: return TTSManager.VietTinySettings.tool
        case .donglao: return TTSManager.DongLaoSettings.tool
        case .ext(let packageId): return packageId
        }
    }

    /// Siri, NghiTTS, vtts chạy trên máy ⇒ "Nhẹ"; tiện ích ⇒ "Online".
    @MainActor
    var badge: TTSVoiceBadge {
        switch self {
        case .siri, .nghi, .vtts, .vipocket, .viettiny, .donglao: return .light
        case .ext: return .online
        }
    }

    /// Giải thích sau nút "?" của tiêu đề sheet.
    var helpText: [LocalizedStringKey] {
        switch self {
        case .siri:
            return ["Giọng Siri tải trong Cài đặt iOS › Trợ năng › Nội dung được đọc › Giọng nói › Tiếng Việt."]
        case .nghi:
            return ["Giọng Piper chạy trên máy, mỗi giọng một file khoảng 61 MB. Tải giọng đầu tiên thì tự tải luôn thư viện phiên âm. Xoá giọng đã tải bằng nút 🗑 cuối hàng (hoặc nhấn giữ)."]
        case .vtts:
            return ["Giọng vtts có sẵn trong app, chạy trên máy, đọc được tiếng Việt, tiếng Anh và câu trộn hai thứ tiếng — không cần tải."]
        case .vipocket:
            // Máy chưa có bộ phiên âm dùng chung thì lượt tải đầu tốn thêm 62,8 MB — nói trước.
            if ViPocketModelStore.needsG2PDownload {
                return ["ViPocket chạy trên máy, hai giọng Ngọc Huyền / Thiền Tâm Đức đọc tiếng Việt, tiếng Anh và câu trộn. Tải model một lần (khoảng 44,7 MB, kèm bộ phiên âm sea_g2p.bin dùng chung với VieNeu thêm khoảng 62,8 MB vì máy chưa có)."]
            }
            return ["ViPocket chạy trên máy, hai giọng Ngọc Huyền / Thiền Tâm Đức đọc tiếng Việt, tiếng Anh và câu trộn. Tải model một lần (khoảng 44,7 MB; bộ phiên âm dùng chung với VieNeu máy đã có)."]
        case .viettiny:
            return ["VietTiny chạy trên máy, 24 giọng miền Bắc / Trung / Nam đọc tiếng Việt, tiếng Anh và câu trộn. Tải một bundle duy nhất (khoảng 7 MB) là đủ cả 24 giọng; không nhân bản giọng."]
        case .donglao:
            return ["DongLao chạy trên máy, 40 giọng preset, đọc tiếng Việt, tiếng Anh và câu trộn. Tải model một lần (khoảng 42,4 MB); từng giọng tải thêm khi cần bằng nút ⬇ của giọng đó."]
        case .ext:
            return ["Danh sách giọng do tiện ích trả về. Thử giọng chạy đúng script của tiện ích."]
        }
    }
}
