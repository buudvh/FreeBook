import Foundation

/// Tổng hợp một đoạn bằng **phím tắt "Siri giọng hay"** (2026-12-13): áp từ điển phiên âm + "Phiên âm tiếng Nhật" **của
/// Siri** (anh Bửu duyệt dùng chung với trình đọc Siri `system`), đưa việc vào `SiriShortcutJobHub`, chờ phím tắt gửi file
/// tiếng về. Trả **dữ liệu đã mã hoá** (thường m4a) như `ExtTTSService` — giải mã và phát thuộc đường remote của `TTSManager`.
///
/// Gọi **một lượt**: thử lại + timeout do `RemoteTTSSynthesisCoordinator` lo (`RemoteTTSAttemptPolicy`) — lỗi
/// `SiriShortcutTTSError` không thử lại (phím tắt chưa chạy thì thử lại cũng vậy), hết giờ thì thử lại như TTS tiện ích
/// (lượt thử lại cùng chữ gộp vào việc phím tắt đang tạo, xem `SiriShortcutJobHub`).
///
/// Chữ chỉ có dấu câu / khoảng trắng ⇒ trả WAV im lặng, không đưa cho phím tắt (Phím tắt tạo tiếng từ chữ rỗng có thể
/// lỗi và dừng cả vòng lặp).
final class SiriShortcutTTSService: Sendable {
    static let shared = SiriShortcutTTSService()

    private init() {}

    func synthesizeData(text: String) async throws -> Data {
        try Task.checkCancellation()
        let spoken = TTSToolPhoneticDictionary.shared.speakableText(text, tool: SiriShortcutTTSSettings.pronunciationTool)
        if PiperTTSService.isUnspeakable(spoken) {
            let spec = PiperTTSService.makeSilenceSpec(text: text, speed: 1.0)
            return WAVEncoder.encodePCM16(samples: spec.samples, sampleRate: spec.sampleRate, channels: 1)
        }
        guard SiriShortcutHTTPServer.shared.status().isListening else {
            // Máy chủ chưa lên (vừa chọn trình đọc / đang bật lại sau lỗi) ⇒ báo lỗi ngay để giọng dự phòng đọc. Bật / tắt
            // máy chủ chỉ do `TTSManager.syncSiriShortcutServer` (theo trình đọc đang chọn).
            AppLogger.shared.log("❌ [SiriShortcut] Máy chủ 127.0.0.1 chưa sẵn sàng khi cần đọc \(text.count) ký tự")
            throw SiriShortcutTTSError.serverUnavailable
        }
        let data = try await SiriShortcutJobHub.shared.synthesize(text: spoken)
        try Task.checkCancellation()
        return data
    }
}
