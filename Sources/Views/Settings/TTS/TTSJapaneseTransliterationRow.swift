import SwiftUI

/// Hàng công tắc **"Phiên âm tiếng Nhật"** — có ở **mọi** trình đọc, giá trị lưu **riêng từng trình đọc** (1.3.973, anh
/// Bửu: "sửa lại nút phiên âm tiếng nhật cho tất cả tts, config lưu riêng mỗi loại tts").
///
/// `tool` đúng bằng `TTSManager.tool` (`system` / `nghitts` / `vieneu` / `vtts` / `packageId` của tiện ích TTS). Đặt
/// **bên trong** một `Section`: mục "Phát âm" của Cài đặt TTS (mọi trình đọc) và màn Giọng dự phòng — cả hai qua
/// `TTSReaderPronunciationRows`, `showsIcon: true` —, và "Tiền xử lý text" của Cấu hình NghiTTS (nhãn chữ trơn).
///
/// Giá trị thật nằm ở `TTSJapaneseTransliterationSettings`. `@State` chỉ khởi tạo một lần lúc View dựng nên đọc lại
/// mỗi lần hàng hiện và mỗi lần `tool` đổi (bài học 1.3.456) — chuyển trình đọc là công tắc hiện đúng giá trị của nó.
struct TTSJapaneseTransliterationRow: View {
    let tool: String
    /// `true` ⇒ nhãn có ô icon "あ" (Cài đặt TTS và màn Giọng dự phòng kiểu thẻ, 2026-12-05); mặc định giữ nhãn chữ trơn cho
    /// Cấu hình NghiTTS.
    let showsIcon: Bool
    @State private var isOn: Bool

    init(tool: String, showsIcon: Bool = false) {
        self.tool = tool
        self.showsIcon = showsIcon
        _isOn = State(initialValue: TTSJapaneseTransliterationSettings.isEnabled(forTool: tool))
    }

    var body: some View {
        Toggle(isOn: Binding(
            get: { isOn },
            set: { newValue in
                isOn = newValue
                TTSJapaneseTransliterationSettings.setEnabled(newValue, forTool: tool)
                AppLogger.shared.log("[TTSSettings] Phiên âm tiếng Nhật (\(tool)): \(newValue ? "bật" : "tắt")")
            }
        )) {
            if showsIcon {
                TTSSettingsIconLabel("Phiên âm tiếng Nhật", icon: .glyph("あ"))
            } else {
                Text("Phiên âm tiếng Nhật")
            }
        }
        .onAppear { isOn = TTSJapaneseTransliterationSettings.isEnabled(forTool: tool) }
        .onChange(of: tool) { _, newTool in
            isOn = TTSJapaneseTransliterationSettings.isEnabled(forTool: newTool)
        }
    }

    /// Đoạn giải thích sau nút "?" của mục "Phát âm" (Cài đặt TTS và màn Giọng dự phòng) — mỗi trình đọc phiên âm một kiểu.
    static func helpParagraph(forTool tool: String) -> LocalizedStringKey {
        switch tool {
        case TTSJapaneseTransliterationSettings.nghiTool:
            return "**Phiên âm tiếng Nhật**: chữ kana và từ romaji (Sakura, arigatou) đọc theo âm tiết Việt. Lưu riêng cho NghiTTS; từ nước ngoài khác theo công tắc **Phiên âm tiếng Anh** ở Cấu hình tiền xử lý."
        case TTSJapaneseTransliterationSettings.vieNeuTool:
            return "**Phiên âm tiếng Nhật**: tên kiểu Nhật viết hoa (Sasuke, Naruto-kun) đọc theo từng âm tiết thay vì theo luật tiếng Anh. Lưu riêng cho VieNeu, chung Nano và Turbo."
        case TTSJapaneseTransliterationSettings.vttsTool:
            return "**Phiên âm tiếng Nhật**: vtts đọc từ Latin không dấu theo tiếng Anh nên tên Nhật (Sakura, Sasuke) có thể sai. Bật để đổi kana và romaji sang âm tiết Việt (Sakura → Xa cư ra) trước khi đọc. Lưu riêng cho vtts, mặc định bật."
        case TTSJapaneseTransliterationSettings.vietTinyTool:
            return "**Phiên âm tiếng Nhật**: VietTiny đọc từ Latin không dấu theo tiếng Anh nên tên Nhật (Sakura, Sasuke) có thể sai. Bật để đổi kana và romaji sang âm tiết Việt trước khi đọc. Lưu riêng cho VietTiny, mặc định bật."
        case TTSJapaneseTransliterationSettings.dongLaoTool:
            return "**Phiên âm tiếng Nhật**: DongLao đọc từ Latin không dấu theo tiếng Anh nên tên Nhật (Sakura, Sasuke) có thể sai. Bật để đổi kana và romaji sang âm tiết Việt trước khi đọc. Lưu riêng cho DongLao, mặc định bật."
        case TTSJapaneseTransliterationSettings.viPocketTool:
            return "**Phiên âm tiếng Nhật**: ViPocket đọc từ Latin không dấu theo tiếng Anh nên tên Nhật (Sakura, Sasuke) có thể sai. Bật để đổi kana và romaji sang âm tiết Việt trước khi đọc. Lưu riêng cho ViPocket, mặc định bật."
        default:
            return "**Phiên âm tiếng Nhật**: chữ kana và từ romaji (Sakura → Xa cư ra) được đổi sang âm tiết Việt trước khi đưa cho giọng đọc. Lưu riêng cho từng trình đọc, mặc định tắt ở trình đọc này."
        }
    }
}
