import Foundation

/// Xoá **mọi dữ liệu TTS** lưu theo `packageId` của một tiện ích lúc gỡ (1.3.1211, anh Bửu: "các ext tts nếu bị gỡ đi thì
/// hãy [xoá] tất cả dữ liệu lưu quan đến nó (bao gồm config, từ điển phiên âm,...)"). Gọi từ
/// `ExtensionTransactionCoordinator.uninstallExtension` — mọi lối gỡ (màn cấu hình, kho, "Gỡ tất cả", màn kiểm tra) đều qua
/// đó; bản ghi (cấu hình `configJson`, ghim, lần dùng) và `localStorage` do coordinator xoá như cũ.
///
/// Xoá: giọng / tốc độ / cao độ / độ dài đoạn / số đoạn tải trước / độ trễ tải trước (`extVoice_` `extRate_` `extPitch_`
/// `extChunkUser_` `extPrefetchUser_` `extPrefetchDelay_<id>` — khoá do `TTSManager` ghi), công tắc "Phiên âm tiếng Nhật"
/// (`TTSJapaneseTransliterationSettings`), công tắc + từ điển phiên âm riêng (`TTSToolPhoneticDictionary`). Khoá thêm mới
/// theo `packageId` của TTS tiện ích thì thêm vào `perToolKeyPrefixes`. Tiện ích không phải TTS không có các khoá này ⇒ gọi
/// cho mọi tiện ích cũng vô hại.
enum TTSToolDataCleaner {
    /// Tiền tố các khoá `UserDefaults` mà `TTSManager` ghi theo `tool` của TTS tiện ích.
    static let perToolKeyPrefixes = [
        "extVoice_", "extRate_", "extPitch_", "extChunkUser_", "extPrefetchUser_", "extPrefetchDelay_"
    ]

    static func removeAll(forTool tool: String) {
        guard !tool.isEmpty, tool != TTSJapaneseTransliterationSettings.vttsTool, tool != TTSJapaneseTransliterationSettings.viPocketTool, tool != TTSJapaneseTransliterationSettings.vietTinyTool, tool != TTSJapaneseTransliterationSettings.dongLaoTool else { return }
        let defaults = UserDefaults.standard
        for prefix in perToolKeyPrefixes {
            defaults.removeObject(forKey: prefix + tool)
        }
        defaults.removeObject(forKey: TTSJapaneseTransliterationSettings.key(forTool: tool))
        defaults.removeObject(forKey: TTSToolPhoneticDictionary.enabledKey(forTool: tool))
        TTSToolPhoneticDictionary.shared.removeTool(tool)
        AppLogger.shared.log("🧹 [TTSToolData] Xoá dữ liệu TTS của \(tool)")
    }
}
