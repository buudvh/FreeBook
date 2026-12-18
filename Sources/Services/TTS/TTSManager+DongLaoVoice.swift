import Foundation

/// Giọng preset **DongLao** (40 giọng, mặc định `lan-anh`) theo khuôn giọng vtts
/// (`vttsDisplayedVoice` / `selectVttsVoice` trong `TTSManager+Vtts.swift`). Tách file riêng như
/// `TTSManager+VieNeuVoice.swift`; hằng khoá, giọng đã lưu (`dongLaoVoiceID`), nạp tham số và nhả
/// runtime nằm ở `TTSManager+DongLao.swift`.
extension TTSManager {
    /// Giọng DongLao mà hàng "Giọng đọc" / sheet chọn giọng hiện: `selectedVoice` khi trình đọc là
    /// DongLao, không thì giọng đã lưu (màn Giọng dự phòng: trình đọc chính là TTS tiện ích,
    /// `selectedVoice` là giọng của engine đó) — khuôn `vttsDisplayedVoice()`. Id lạ lùi về giọng
    /// mặc định qua `DongLaoVoiceCatalog.resolvedVoiceID`.
    func dongLaoDisplayedVoice() -> DongLaoVoiceCatalog.Voice {
        let id = DongLaoVoiceCatalog.resolvedVoiceID(
            tool == DongLaoSettings.tool ? selectedVoice : Self.dongLaoVoiceID
        )
        // `resolvedVoiceID` chỉ trả id có trong catalog (hoặc mặc định) nên tra luôn thấy.
        return DongLaoVoiceCatalog.voice(id: id) ?? DongLaoVoiceCatalog.voices[0]
    }

    /// Chọn giọng DongLao (sheet chọn giọng). Trình đọc là DongLao ⇒ gán `selectedVoice` (`didSet`
    /// lưu `donglaoVoice` + bỏ phần đệm; giọng khác ⇒ `TTSSettingsSnapshot` khác ⇒ đóng Cài đặt là
    /// dựng lại đoạn) rồi nạp sẵn giọng mới. Trình đọc khác (chọn cho giọng dự phòng) ⇒ chỉ ghi khoá
    /// `donglaoVoice` — gán `selectedVoice` lúc đó là ghi đè giọng của engine kia.
    func selectDongLaoVoice(_ voice: DongLaoVoiceCatalog.Voice) {
        AppLogger.shared.log("[TTSRoute] chon giong donglao \(voice.id) (trinh doc=\(tool))")
        guard tool == DongLaoSettings.tool else {
            UserDefaults.standard.set(voice.id, forKey: DongLaoSettings.voiceKey)
            return
        }
        guard selectedVoice != voice.id else { return }
        selectedVoice = voice.id
        scheduleNghiWarmUp()
    }
}
