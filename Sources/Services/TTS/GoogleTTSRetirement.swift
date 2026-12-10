import Foundation

/// Trình đọc **Google Cloud TTS** (`tool == "google"`, REST `readaloud.googleapis.com` + API key) đã gỡ khỏi app — anh Bửu:
/// "giúp tôi gỡ google tts". Không còn service, sheet chọn giọng, hàng Picker, ô API key, nạp gộp nhiều đoạn, CI không nhồi
/// key nữa.
///
/// Một chỗ giữ tên cũ để mọi nơi cùng nhận ra phần sót (khuôn `LuatNhanRetirement`):
/// - `removeLeftovers()` — gọi **dòng đầu** `TTSManager.init`, trước khi đọc `ttsTool`: máy đang chọn Google ⇒ về trình đọc
///   mặc định (`fallbackTool` = vtts từ 1.3.1260, cũng là mặc định khi chưa chọn gì; 1.3.1220–1.3.1259 là Siri `system`). Phải chạy trước vì `TTSManager.isExtensionTool` không còn loại trừ
///   `"google"` ⇒ giá trị sót sẽ bị coi là TTS tiện ích không có đường dẫn. Rồi xoá mọi khoá cài đặt của Google (tốc độ,
///   cao độ, giọng, độ dài đoạn, số đoạn / độ trễ tải trước, API key cá nhân) + công tắc "Phiên âm tiếng Nhật", công tắc và
///   từ điển phiên âm riêng của Google (`TTSToolDataCleaner`). Kiểm mỗi lần mở app (vài phép đọc `UserDefaults` + một phép
///   tra bảng trong RAM), không cần cờ "đã chạy": lần đầu dọn sạch, các lần sau không còn gì và không ghi log.
/// - `BackupSettingsArchiver` chặn `legacySettingKeys` ở cả hai chiều và đổi `ttsTool` = `"google"` của bản sao lưu cũ thành
///   `fallbackTool` lúc khôi phục.
/// - `TTSToolPhoneticDictionary.mergeBackup` bỏ qua nhánh `legacyTool` của bản sao lưu cũ.
enum GoogleTTSRetirement {
    static let legacyTool = "google"
    /// `VttsTTSService.tool` (không cô lập actor), không dùng `TTSManager.VttsSettings.tool` — enum này không thuộc MainActor.
    static let fallbackTool = VttsTTSService.tool
    static let toolKey = "ttsTool"

    /// Khoá do trình đọc Google ghi — `TTSManager` (`googleRate` … `googlePrefetchDelay`) và ô API key cá nhân của Cài đặt TTS.
    static let legacySettingKeys: Set<String> = [
        "googleRate",
        "googlePitch",
        "googleVoice",
        "googleChunk",
        "googlePrefetchCount",
        "googlePrefetchDelay",
        "google_cloud_tts_custom_api_key"
    ]

    /// Khoá theo `tool` của các tính năng dùng chung (công tắc "Phiên âm tiếng Nhật", công tắc từ điển phiên âm riêng).
    static var perToolSettingKeys: Set<String> {
        [
            TTSJapaneseTransliterationSettings.key(forTool: legacyTool),
            TTSToolPhoneticDictionary.enabledKey(forTool: legacyTool)
        ]
    }

    static func removeLeftovers() {
        let defaults = UserDefaults.standard
        if defaults.string(forKey: toolKey) == legacyTool {
            defaults.set(fallbackTool, forKey: toolKey)
            AppLogger.shared.log("🧹 [GoogleTTS] Trình đọc Google TTS đã gỡ — chuyển trình đọc sang \(fallbackTool)")
        }

        let removedKeys = legacySettingKeys.filter { defaults.object(forKey: $0) != nil }
        for key in removedKeys {
            defaults.removeObject(forKey: key)
        }

        let hasToolData = perToolSettingKeys.contains { defaults.object(forKey: $0) != nil }
            || !TTSToolPhoneticDictionary.shared.all(tool: legacyTool).isEmpty
        if hasToolData {
            TTSToolDataCleaner.removeAll(forTool: legacyTool)
        }

        if !removedKeys.isEmpty {
            AppLogger.shared.log("🧹 [GoogleTTS] Đã xoá \(removedKeys.count) khoá cài đặt của Google TTS")
        }
    }

    /// Giá trị ghi vào `UserDefaults` khi khôi phục bản sao lưu: `ttsTool` = Google ⇒ `fallbackTool` (vtts), còn lại giữ nguyên.
    static func restoredValue(_ value: Any, forKey key: String) -> Any {
        guard key == toolKey, value as? String == legacyTool else { return value }
        return fallbackTool
    }
}
