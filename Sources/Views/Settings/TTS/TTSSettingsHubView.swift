import SwiftUI

/// Màn "Nghe truyện (TTS)" (Cài đặt → Đọc & Nghe). Chuyển nguyên 3 nhóm từ `TTSSettingsSection` cũ (1.3.520);
/// chỉ rút gọn tiêu đề nhóm vì tiêu đề màn đã là TTS.
struct TTSSettingsHubView: View {
    var body: some View {
        Form { Group {
            Section(header: Text("Chung")) {
                NavigationLink(destination: TTSSettingsView(isPresentedAsSheet: false)) {
                    Label("Cài đặt TTS", systemImage: "waveform")
                }
                NavigationLink(destination: TTSReplacementManagerView()) {
                    Label("Quản lý thay thế ký tự", systemImage: "pencil.and.outline")
                }
                // Từ điển phiên âm chung cho mọi trình đọc (1.3.1213) — từ điển riêng của trình đọc vẫn thắng.
                TTSToolPhoneticDictionaryRows.common
            }
            Section(header: Text("NghiTTS")) {
                // Một lối vào duy nhất: hub gom thông tin model **và** 3 mục quản lý (trước đây 3 nav rời ở đây).
                NavigationLink(destination: NghiTTSSettingsHubView()) {
                    Label("Cài đặt NghiTTS", systemImage: "waveform.and.mic")
                }
            }
            // Màn VieNeu đứng riêng: nó là engine thứ hai, không phải tuỳ chọn của NghiTTS/Piper.
            Section(header: Text("VieNeu")) {
                NavigationLink(destination: VieNeuTTSSettingsView()) {
                    Label("Cài đặt VieNeu TTS", systemImage: "waveform.badge.plus")
                }
            }
        }.glassSheetRows() }
        .backPageTitle("Nghe truyện (TTS)")
        // Hub hiện lại ⇒ Cài đặt TTS đẩy từ đây đã đóng: đọc tiếp nếu chưa (phòng khi `onDisappear` của nó không chạy).
        .onAppear { TTSSettingsPauseSession.finish(caller: "TTSSettingsHubView.onAppear") }
    }

    /// Tên hiển thị của engine theo giá trị `ttsTool` (khoá UserDefaults `TTSManager` ghi): dùng cho chữ phụ của
    /// dòng "Nghe truyện (TTS)" ở tab Cài đặt và dòng "TTS" của màn Theo dõi nhiệt.
    static func engineName(for tool: String) -> String {
        switch tool {
        case "nghitts": return "NghiTTS"
        case "vieneu": return VieNeuModelChoice.current == .turbo ? "VieNeu Turbo" : "VieNeu"
        case TTSManager.VttsSettings.tool: return "vtts"
        case TTSManager.ViPocketSettings.tool: return "ViPocket"
        case TTSManager.VietTinySettings.tool: return "VietTiny"
        case TTSManager.DongLaoSettings.tool: return "DongLao"
        case "system": return "Siri"
        default: return "Extension"
        }
    }
}
