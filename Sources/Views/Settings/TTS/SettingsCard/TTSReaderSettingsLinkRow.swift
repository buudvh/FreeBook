import SwiftUI

/// Lối vào **trang cài đặt riêng** của trình đọc offline ở mục "Nâng cao" — dùng chung Cài đặt TTS kiểu thẻ (`+Advanced`) và
/// màn Giọng dự phòng (`TTSFallbackVoiceSettingsView`, 2026-12-05). VieNeu ⇒ "Cài đặt VieNeu TTS", NghiTTS ⇒ "Cài đặt
/// NghiTTS"; trình đọc khác không có hàng nào (Siri, vtts; TTS tiện ích có "Cấu hình tiện ích" do Cài đặt TTS tự vẽ).
/// Đặt **bên trong** một `Section`.
struct TTSReaderSettingsLinkRow: View {
    let tool: String
    /// Mở từ màn Giọng dự phòng ⇒ trang Cài đặt VieNeu TTS chỉ lưu lựa chọn giọng, không chuyển trình đọc chính.
    var selectsForFallback = false

    /// Trình đọc có trang cài đặt riêng không — màn Giọng dự phòng dựa vào đây để bỏ hẳn thẻ "Nâng cao" (thẻ rỗng vẫn hiện
    /// tiêu đề).
    static func hasLink(forTool tool: String) -> Bool {
        tool == TTSJapaneseTransliterationSettings.vieNeuTool || tool == TTSJapaneseTransliterationSettings.nghiTool
    }

    /// Cấu hình cố định của hai model VieNeu — giải thích của mục "Nâng cao" khi trình đọc là VieNeu.
    static let vieNeuEngineConfigHelp: LocalizedStringKey =
        "Nano luôn chạy Cân bằng (8 bước) + 2 luồng, không chờ bận. Turbo luôn 2 luồng trên lõi hiệu năng."

    var body: some View {
        if tool == TTSJapaneseTransliterationSettings.vieNeuTool {
            NavigationLink(destination: VieNeuTTSSettingsView(selectsForFallback: selectsForFallback)) {
                TTSSettingsIconLabel("Cài đặt VieNeu TTS", icon: .system("slider.horizontal.3"))
            }
        } else if tool == TTSJapaneseTransliterationSettings.nghiTool {
            NavigationLink(destination: NghiTTSSettingsHubView()) {
                TTSSettingsIconLabel("Cài đặt NghiTTS", icon: .system("slider.horizontal.3"))
            }
        }
    }
}
