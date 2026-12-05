import SwiftUI

/// Mục **"Tốc độ"** của màn Cài đặt TTS kiểu thẻ (2026-12-05, mockup anh Bửu duyệt; thay "Cấu hình giọng nói" cũ): thanh
/// "Tốc độ nghe" cho mọi trình đọc, thêm "Tốc độ tổng hợp" (VieNeu Nano), "Tự đọc nhanh tối đa" (vtts), "Cao độ" (chỉ Siri
/// — engine local và TTS tiện ích không chỉnh được cao độ nên hàng không còn hiện mờ ở đó). ↺ trên tiêu đề = "Đặt lại" cũ
/// (tốc độ, cao độ, tốc độ tổng hợp Nano, mức tự đọc nhanh của vtts).
///
/// Dải và bước lấy từ chính sách của engine: `TTSSpeedPolicy.playbackRange` (cùng nguồn với
/// `NghiAudioPlayerQueue.clampedRate` — từng lệch UI 5,0× / engine 2,0×), `VieNeuSynthesisPolicy.synthesisSpeedRange` bước
/// 0,05, `VttsTTSService.nativeSpeedRange` bước 0,1, cao độ 0,5–2,0 bước 0,1.
extension TTSSettingsView {
    var speedSection: some View {
        Section {
            TTSSettingsSliderRow(
                "Tốc độ nghe",
                value: $ttsManager.speed,
                range: TTSSpeedPolicy.playbackRange,
                step: 0.1,
                decimals: 1,
                // Giọng Turbo: dòng "theo kịp tới…" luôn có mặt, vượt mức thì đổi thành cảnh báo cam tại chỗ.
                footer: isVieNeuTurboSelected ? vieNeuTurboSpeedFooter : nil
            )
            // Nano: cạnh thanh Tốc độ để thấy tích hai thanh (tốc độ nghe = tổng hợp × phát). Turbo không có tốc độ tổng hợp.
            if ttsManager.tool == "vieneu" && !isVieNeuTurboSelected {
                vieNeuSynthesisSpeedSliderRow
            }
            // vtts (1.3.1037): tự đọc nhanh tới đâu, phần còn lại trình phát kéo.
            if ttsManager.tool == TTSManager.VttsSettings.tool {
                VttsNativeSpeedSliderRow(playbackSpeed: ttsManager.speed)
            }
            if ttsManager.tool == "system" {
                TTSSettingsSliderRow("Cao độ", value: $ttsManager.pitch, range: 0.5...2.0, step: 0.1, decimals: 1)
            }
        } header: {
            TTSSettingsSectionHeader("Tốc độ", help: speedHelpParagraphs, resetLabel: "Đặt lại tốc độ", onReset: resetSpeedSettings)
        }
    }

    private var speedHelpParagraphs: [LocalizedStringKey] {
        if ttsManager.tool == "vieneu" { return Self.vieNeuSpeedHelp }
        if ttsManager.tool == TTSManager.VttsSettings.tool { return VttsNativeSpeedRow.helpParagraphs }
        return []
    }

    /// Giải thích của mục Tốc độ khi trình đọc là VieNeu (chữ của nút "?" "Cấu hình giọng nói" cũ).
    private static let vieNeuSpeedHelp: [LocalizedStringKey] = [
        "Turbo luôn tổng hợp ở tốc độ gốc, tốc độ nghe chỉnh bằng thanh Tốc độ. Turbo theo kịp tới khoảng 2,0×. Giọng Nano có thêm Tốc độ tổng hợp.",
        "**Tốc độ tổng hợp (Nano)**: model nói nhanh hơn, máy mát hơn. 1,15× ít lặp chữ nhất, quá 1,25× mất chữ. Tốc độ nghe thực tế = tốc độ tổng hợp × Tốc độ."
    ]

    /// ↺ của mục Tốc độ — như nút "Đặt lại" của "Cấu hình giọng nói" cũ.
    private func resetSpeedSettings() {
        ttsManager.speed = 1.0
        ttsManager.pitch = 1.0
        resetVieNeuSynthesisSpeed()
        resetVttsNativeSpeedMax()
    }

    /// Mức "Tự đọc nhanh tối đa" của vtts về mặc định (xoá khoá — `@AppStorage` của hàng tự cập nhật). Trình đọc khác ⇒ không đụng.
    private func resetVttsNativeSpeedMax() {
        guard ttsManager.tool == TTSManager.VttsSettings.tool else { return }
        TTSManager.VttsSettings.resetNativeSpeedMax()
    }
}
