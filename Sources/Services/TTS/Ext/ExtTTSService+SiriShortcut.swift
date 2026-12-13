import Foundation

/// Định tuyến tổng hợp của **đường remote** theo `tool` (2026-12-13): `SiriShortcutTTSSettings.tool` ⇒ phím tắt
/// "Siri giọng hay" (`SiriShortcutTTSService`), còn lại ⇒ TTS tiện ích như cũ.
///
/// Mọi chỗ tổng hợp remote (`TTSManager.startPrefetchTask`, `playExtensionTTS`, lượt thử online của giọng dự phòng,
/// `TTSChapterPrefetcher`, `TTSNextChapterPrefixSynthesizer`) gọi hàm này thay cho `synthesizeData(text:voice:…)` — thêm chỗ
/// tổng hợp remote mới thì cũng gọi hàm này, đừng gọi thẳng bản theo `localPath` (phím tắt không có tiện ích nào để tra).
extension ExtTTSService {
    func synthesizeData(
        tool: String,
        text: String,
        voice: String,
        localPath: String,
        configJson: String
    ) async throws -> Data {
        if tool == SiriShortcutTTSSettings.tool {
            return try await SiriShortcutTTSService.shared.synthesizeData(text: text)
        }
        return try await synthesizeData(text: text, voice: voice, localPath: localPath, configJson: configJson)
    }
}
