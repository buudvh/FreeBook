import SwiftUI

/// Thẻ **"Âm lượng"** (1.3.1294, anh Bửu duyệt mockup https://claude.ai/artifact/7ZzV3mCYhcTzJd5iFP432P): ngay dưới thẻ Tốc độ
/// của Cài đặt TTS (trình đọc là vtts / NghiTTS / VieNeu / ViPocket / VietTiny / DongLao) và của màn Giọng dự phòng — hai màn cùng đọc / ghi mức của trình đọc
/// đó (`TTSOfflineVolumeSettings`). Một thanh 10–150 %, bước 10; ↺ về 100 %; giải thích sau "?". Siri / TTS tiện ích không có
/// thẻ này (tiếng online không bị nhân).
///
/// Nơi dùng gắn `.id(engine)`: khoá `@AppStorage` theo trình đọc, đổi trình đọc là dựng thẻ mới với khoá mới.
struct TTSOfflineVolumeSection: View {
    let engine: TTSOfflineVolumeSettings.Engine
    @AppStorage private var storedPercent: Int

    static let helpParagraphs: [LocalizedStringKey] = [
        "Mức to nhỏ riêng của từng trình đọc offline: vtts, NghiTTS, VieNeu, ViPocket, VietTiny, DongLao mỗi trình đọc nhớ một mức (VieNeu Nano, Turbo và đọc lai chung một mức). Ở **100%** app tự kéo tiếng của mọi trình offline về cùng một mốc to nhỏ như giọng online g.tts, nên đổi trình đọc hay giọng dự phòng không còn lệch tiếng.",
        "Dưới 100% nhỏ đi, trên 100% to lên quanh mốc đó; app tự ghìm đỉnh để khỏi vỡ tiếng — kéo quá to vẫn có thể rè. Cài đặt TTS và màn Giọng dự phòng dùng chung mức này.",
        "Đổi mức không phải tạo lại tiếng: đóng Cài đặt là nghe mức mới từ đoạn kế (đoạn đang đọc dở giữ mức cũ tới hết đoạn). Nút ▶ thử giọng cũng theo mức này."
    ]

    init(engine: TTSOfflineVolumeSettings.Engine) {
        self.engine = engine
        _storedPercent = AppStorage(wrappedValue: TTSOfflineVolumeSettings.defaultPercent, TTSOfflineVolumeSettings.key(for: engine))
    }

    var body: some View {
        Section {
            TTSSettingsSliderRow(
                "Âm lượng",
                value: percentBinding,
                range: Double(TTSOfflineVolumeSettings.range.lowerBound)...Double(TTSOfflineVolumeSettings.range.upperBound),
                step: Double(TTSOfflineVolumeSettings.step),
                decimals: 0,
                valueText: { "\(Int($0.rounded()))%" }
            )
        } header: {
            TTSSettingsSectionHeader(
                "Âm lượng",
                help: Self.helpParagraphs,
                resetLabel: "Đặt lại âm lượng",
                onReset: { storedPercent = TTSOfflineVolumeSettings.defaultPercent }
            )
        }
    }

    private var percentBinding: Binding<Double> {
        Binding(
            get: { Double(TTSOfflineVolumeSettings.clamped(storedPercent)) },
            set: { newValue in
                let percent = TTSOfflineVolumeSettings.clamped(Int(newValue.rounded()))
                if percent != storedPercent { storedPercent = percent }
            }
        )
    }
}
