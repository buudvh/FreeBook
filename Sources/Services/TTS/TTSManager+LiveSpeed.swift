import Foundation

/// Đổi **tốc độ phát giữa lúc đọc** từ popup "Tốc độ phát" của sheet nghe mini (`TTSSpeedPopup`, 2026-12-05).
///
/// Khác sheet Cài đặt TTS: popup không mở phiên `TTSSettingsPauseSession` (không tạm dừng, không chụp
/// `TTSSettingsSnapshot` rồi dựng lại đoạn khi đóng) — anh Bửu chỉnh tốc độ trong lúc nghe. Gán `speed` đã đủ cho gần hết
/// trình đọc: `didSet` lưu khoá tốc độ của trình đọc + `updatePlaybackParams` kéo trình phát ngay (VieNeu / NghiTTS / vtts
/// qua `NghiAudioPlayerQueue.updateRate`, TTS tiện ích qua `AVAudioPlayer.rate`; Siri nhận từ đoạn kế tiếp). Tiếng đã nạp
/// sẵn của các trình đọc này không phụ thuộc tốc độ phát (VieNeu đưa vào model **tốc độ tổng hợp**, NghiTTS luôn 1,0).
///
/// Ngoại lệ: **vtts tự đọc nhanh** theo tốc độ nghe (`vttsNativeSpeed(forListeningSpeed:)`, trần "vtts tự đọc nhanh tối
/// đa" — mặc định 1,0 ⇒ thường không đổi). Tốc độ tự đọc đổi ⇒ tiếng đã nạp sẵn mang tốc độ cũ mà trình phát lại kéo theo tỉ
/// lệ mới ⇒ nghe sai tốc độ. Lúc popup đóng bỏ tiếng từ đoạn sau đoạn đang phát + prefix chương kế rồi nạp lại — cùng đường
/// đổi tốc độ tổng hợp VieNeu (`discardVieNeuAudioAfterCurrent`). Gọi **một lần** khi popup đóng, không theo từng nấc kéo
/// (mỗi lần bỏ là huỷ lượt tổng hợp đang bay).
extension TTSManager {
    func liveSpeedChangeDidFinish(from oldSpeed: Double) {
        guard abs(oldSpeed - speed) > 0.0001 else { return }
        AppLogger.shared.log("[TTSRoute] popup toc do: \(oldSpeed)x -> \(speed)x (trinh doc=\(tool))")
        if tool == ViPocketSettings.tool {
            // ViPocket tự đọc nhanh theo tốc độ nghe như vtts ⇒ tiếng nạp sẵn mang tốc độ cũ.
            let oldNative = ViPocketTTSService.clampedNativeSpeed(oldSpeed)
            let newNative = ViPocketTTSService.clampedNativeSpeed(speed)
            guard abs(oldNative - newNative) > 0.0001 else { return }
            discardVieNeuAudioAfterCurrent(reason: "vipocket doi toc do tu doc \(oldNative)x -> \(newNative)x")
            return
        }
        guard tool == VttsSettings.tool else { return }
        let oldNative = Self.vttsNativeSpeed(forListeningSpeed: oldSpeed)
        let newNative = Self.vttsNativeSpeed(forListeningSpeed: speed)
        guard abs(oldNative - newNative) > 0.0001 else { return }
        discardVieNeuAudioAfterCurrent(reason: "vtts doi toc do tu doc \(oldNative)x -> \(newNative)x")
    }
}
