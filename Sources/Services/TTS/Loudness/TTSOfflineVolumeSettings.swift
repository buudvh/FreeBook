import Foundation

/// Mức **âm lượng phát** của từng trình đọc offline (1.3.1294, anh Bửu: "thêm điều chỉnh âm lượng cho các tts offline" — giọng
/// offline làm dự phòng cho giọng online to nhỏ không đều, anh muốn tự kéo bằng tai cho đều; không tự cân mức).
///
/// - Mỗi trình đọc một mức: vtts, NghiTTS, VieNeu (Nano, Turbo, đọc lai chung một mức). 10–150 %, bước 10, mặc định 100.
///   Cài đặt TTS và màn Giọng dự phòng cùng đọc / ghi mức này (`TTSOfflineVolumeSection`).
/// - Khoá **mới** `ttsOfflineVolumePercent<Trình đọc>` — không dấu chấm vì thẻ Âm lượng đọc bằng `@AppStorage`; chữ đầu viết
///   thường nên sao lưu cài đặt tự mang theo. Khoá `ttsVolumeOffsets` còn sót của hàng Âm lượng theo giọng (1.3.1047–1049, đã
///   gỡ) **không** dùng lại.
/// - Áp lúc phát (`TTSPlaybackVolumeStage`), không vào khoá tổng hợp / `TTSSettingsSnapshot` ⇒ đổi mức không tổng hợp lại,
///   áp từ đoạn được đưa vào trình phát sau đó.
enum TTSOfflineVolumeSettings {
    typealias Engine = TTSOnlineFallbackSettings.Engine

    static let range = 10...150
    static let step = 10
    static let defaultPercent = 100

    static func key(for engine: Engine) -> String {
        switch engine {
        case .vtts: return "ttsOfflineVolumePercentVtts"
        case .nghitts: return "ttsOfflineVolumePercentNghitts"
        case .vieneu: return "ttsOfflineVolumePercentVieneu"
        case .vipocket: return "ttsOfflineVolumePercentVipocket"
        case .viettiny: return "ttsOfflineVolumePercentViettiny"
        case .donglao: return "ttsOfflineVolumePercentDonglao"
        }
    }

    static func percent(for engine: Engine, defaults: UserDefaults = .standard) -> Int {
        guard defaults.object(forKey: key(for: engine)) != nil else { return defaultPercent }
        return clamped(defaults.integer(forKey: key(for: engine)))
    }

    /// Hệ số nhân mẫu của `engine` (1 = giữ nguyên).
    static func factor(for engine: Engine) -> Float {
        Float(percent(for: engine)) / 100
    }

    /// Hệ số nhân mẫu cho tiếng của `tool` (`TTSManager.tool` hoặc rawValue của engine dự phòng). Không phải trình đọc offline
    /// (Siri, TTS tiện ích) ⇒ 1: tiếng online không bao giờ bị nhân.
    static func factor(forTool tool: String) -> Float {
        guard let engine = Engine(rawValue: tool) else { return 1 }
        return factor(for: engine)
    }

    /// Làm tròn về bước 10 rồi kẹp vào dải.
    static func clamped(_ value: Int) -> Int {
        let rounded = Int((Double(value) / Double(step)).rounded()) * step
        return min(range.upperBound, max(range.lowerBound, rounded))
    }
}
