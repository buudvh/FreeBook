import Foundation

/// Công tắc **"Phiên âm tiếng Nhật"** — có ở **mọi** trình đọc, lưu **riêng từng trình đọc** (1.3.973, anh Bửu: "sửa lại
/// nút phiên âm tiếng nhật cho tất cả tts, config lưu riêng mỗi loại tts").
///
/// ## Khoá
/// `ttsJapaneseTransliterationEnabled.<tool>` với `tool` đúng bằng `TTSManager.tool`: `system` (Siri), `nghitts`,
/// `vieneu` (Nano và Turbo chung một trình đọc), còn lại là `packageId` của tiện ích TTS — mỗi tiện ích một khoá.
///
/// ## Giá trị khi chưa có khoá theo trình đọc
/// - `nghitts`: lấy công tắc cũ "Phiên âm tiếng Anh/Nhật" (`preprocessorTransliterationEnabled`, thiếu = bật);
/// - `vieneu`: lấy công tắc cũ "Đọc tên Nhật theo âm tiết" (`vieneuJapaneseNameSyllablesEnabled`, thiếu = bật);
/// - vtts / ViPocket / VietTiny / DongLao: **bật** (1.3.1386, anh Bửu: "mặc định các tts offline để bật phiên âm nhật
///   và từ điển phiên âm") — trước đó mặc định tắt; không ghi khoá khi đọc mặc định nên người dùng đã tắt
///   thủ công (khoá có giá trị `false`) vẫn được tôn trọng, chỉ máy chưa từng gạt mới đổi sang bật;
/// - Siri / tiện ích: **tắt** — không phải trình offline, giữ nguyên cách đọc cũ.
///
/// Hai trình đọc có khoá cũ được **chép sang khoá mới ở lần đọc đầu** (`isEnabled`): từ đó gạt công tắc cũ (nay chỉ còn
/// là "Phiên âm tiếng Anh" của NghiTTS) không kéo theo tiếng Nhật. Khoá cũ giữ nguyên, không xoá.
///
/// ## Mỗi trình đọc làm gì khi bật
/// - NghiTTS: nhánh tiếng Nhật của `TextPreprocessor` (kana → romaji, romaji → âm tiết Việt);
/// - VieNeu: tên kiểu Nhật viết hoa đọc theo âm tiết (`VieNeuJapaneseNameReader`);
/// - Siri / tiện ích / vtts / ViPocket / VietTiny / DongLao: `TTSJapaneseTextTransliterator` đổi chữ trong
///   `OfflineTTSTextPipeline` (profile `.spelling`) hoặc ở tầng service (Siri / tiện ích).
enum TTSJapaneseTransliterationSettings {
    static let keyPrefix = "ttsJapaneseTransliterationEnabled."

    static let nghiTool = "nghitts"
    static let vieNeuTool = "vieneu"
    static let siriTool = "system"
    /// = `TTSManager.VttsSettings.tool`; khoá `ttsJapaneseTransliterationEnabled.vtts`, thiếu = bật (1.3.1386).
    static let vttsTool = "vtts"
    /// = `ViPocketModelStore.tool`; khoá `ttsJapaneseTransliterationEnabled.vipocket`, thiếu = bật (1.3.1386).
    static let viPocketTool = "vipocket"
    /// = `VietTinyModelStore.tool`; khoá `ttsJapaneseTransliterationEnabled.viettiny`, thiếu = bật (1.3.1386).
    static let vietTinyTool = "viettiny"
    /// = `DongLaoModelStore.tool`; khoá `ttsJapaneseTransliterationEnabled.donglao`, thiếu = bật (1.3.1386).
    static let dongLaoTool = "donglao"

    /// Trình đọc **offline** — phiên âm tiếng Nhật mặc định bật khi chưa có khoá (1.3.1386).
    static let offlineTools: Set<String> = [nghiTool, vieNeuTool, vttsTool, viPocketTool, vietTinyTool, dongLaoTool]

    static func key(forTool tool: String) -> String {
        keyPrefix + tool
    }

    /// Gọi được từ thread bất kỳ (chỉ đọc / ghi `UserDefaults`). Đường nóng: gọi cho từng đoạn trước khi tổng hợp.
    static func isEnabled(forTool tool: String, defaults: UserDefaults = .standard) -> Bool {
        let storageKey = key(forTool: tool)
        // Đã gạt thủ công (kể cả tắt) ⇒ tôn trọng giá trị đã lưu.
        if let stored = defaults.object(forKey: storageKey) as? Bool { return stored }
        if let legacy = legacyValue(forTool: tool, defaults: defaults) {
            defaults.set(legacy, forKey: storageKey)
            return legacy
        }
        // Chưa từng gạt: trình offline mặc định bật (1.3.1386), không ghi khoá để còn phân
        // biệt được "chưa gạt" với "đã tắt thủ công" ở các lượt đổi mặc định sau.
        return offlineTools.contains(tool)
    }

    static func setEnabled(_ enabled: Bool, forTool tool: String, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: key(forTool: tool))
    }

    /// Giá trị của công tắc cũ; `nil` = trình đọc chưa từng có công tắc phiên âm tiếng Nhật.
    private static func legacyValue(forTool tool: String, defaults: UserDefaults) -> Bool? {
        switch tool {
        case nghiTool:
            return defaults.object(forKey: PreprocessorSettingKey.transliterationEnabled) as? Bool ?? true
        case vieNeuTool:
            return defaults.object(forKey: VieNeuJapaneseNameReader.enabledKey) as? Bool ?? true
        default:
            return nil
        }
    }
}
