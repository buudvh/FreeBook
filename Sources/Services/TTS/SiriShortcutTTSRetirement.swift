import Foundation

/// Trình đọc **"Siri giọng hay (Phím tắt)"** (`tool == "siriShortcut"`, 1.3.1299 — phím tắt iOS tạo tiếng Siri, app phát
/// qua máy chủ 127.0.0.1) đã gỡ ở 1.3.1303 — anh Bửu: "không được, bỏ cách này đi, revert lại trình đọc siri qua phím tắt
/// đi". Khuôn `GoogleTTSRetirement`:
/// - `removeLeftovers()` — gọi ngay sau `GoogleTTSRetirement.removeLeftovers()` ở đầu `TTSManager.init`, **trước** khi đọc
///   `ttsTool`: máy đang chọn trình đọc này ⇒ về `fallbackTool` (vtts, trình đọc mặc định). Phải chạy trước vì
///   `TTSManager.isExtensionTool` coi mọi `tool` lạ là TTS tiện ích ⇒ giá trị sót thành tiện ích không có đường dẫn, không
///   đọc được. Rồi xoá 5 khoá cài đặt `siriShortcut*`. Kiểm mỗi lần mở app (vài phép đọc `UserDefaults`), không cần cờ
///   "đã chạy": lần sau không còn gì, không ghi log.
/// - `BackupSettingsArchiver` chặn `legacySettingKeys` ở cả hai chiều và đổi `ttsTool` = trình đọc này của bản sao lưu
///   thành `fallbackTool` lúc khôi phục (`restoredValue`).
enum SiriShortcutTTSRetirement {
    static let legacyTool = "siriShortcut"
    /// `VttsTTSService.tool` (không cô lập actor) — như `GoogleTTSRetirement.fallbackTool`.
    static let fallbackTool = VttsTTSService.tool

    /// Cổng máy chủ, mã bí mật, tên phím tắt, tốc độ, độ dài đoạn của trình đọc đã gỡ.
    static let legacySettingKeys: Set<String> = [
        "siriShortcutPort",
        "siriShortcutToken",
        "siriShortcutName",
        "siriShortcutRate",
        "siriShortcutChunk"
    ]

    static func removeLeftovers() {
        let defaults = UserDefaults.standard
        if defaults.string(forKey: GoogleTTSRetirement.toolKey) == legacyTool {
            defaults.set(fallbackTool, forKey: GoogleTTSRetirement.toolKey)
            AppLogger.shared.log("🧹 [SiriShortcut] Trình đọc Siri giọng hay (Phím tắt) đã gỡ — chuyển trình đọc sang \(fallbackTool)")
        }

        let removedKeys = legacySettingKeys.filter { defaults.object(forKey: $0) != nil }
        for key in removedKeys {
            defaults.removeObject(forKey: key)
        }
        if !removedKeys.isEmpty {
            AppLogger.shared.log("🧹 [SiriShortcut] Đã xoá \(removedKeys.count) khoá cài đặt của trình đọc Phím tắt")
        }
    }

    /// Giá trị ghi vào `UserDefaults` khi khôi phục bản sao lưu: `ttsTool` = trình đọc này ⇒ `fallbackTool`, còn lại giữ nguyên.
    static func restoredValue(_ value: Any, forKey key: String) -> Any {
        guard key == GoogleTTSRetirement.toolKey, value as? String == legacyTool else { return value }
        return fallbackTool
    }
}
