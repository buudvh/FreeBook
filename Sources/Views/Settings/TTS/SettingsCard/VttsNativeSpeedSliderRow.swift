import SwiftUI

/// Hàng **"Tự đọc nhanh tối đa"** của mục Tốc độ khi trình đọc là vtts (Cài đặt TTS kiểu thẻ, 2026-12-05, mockup anh Bửu
/// duyệt). Cùng khoá, dải, bước và cách lưu với `VttsNativeSpeedRow` (màn Giọng dự phòng giữ hàng đó); dòng số "vtts đọc X ·
/// trình phát kéo thêm Y" luôn có mặt dưới thanh. Giải thích ở nút "?" của mục (`VttsNativeSpeedRow.helpParagraphs`).
///
/// Lưu bằng `@AppStorage` (khoá không dấu chấm) ⇒ nút ↺ của mục xoá khoá (`VttsSettings.resetNativeSpeedMax`) là hàng tự
/// cập nhật.
struct VttsNativeSpeedSliderRow: View {
    /// Tốc độ nghe (thanh Tốc độ nghe) — chỉ để tính dòng số bên dưới.
    let playbackSpeed: Double

    @AppStorage(TTSManager.VttsSettings.nativeSpeedMaxKey)
    private var storedMaximum = TTSManager.VttsSettings.defaultNativeSpeedMax

    init(playbackSpeed: Double) {
        self.playbackSpeed = playbackSpeed
    }

    var body: some View {
        let maximum = VttsTTSService.clampedNativeSpeed(storedMaximum)
        let native = VttsTTSService.clampedNativeSpeed(min(playbackSpeed, maximum))
        TTSSettingsSliderRow(
            "Tự đọc nhanh tối đa",
            value: maximumBinding,
            range: VttsTTSService.nativeSpeedRange,
            step: 0.1,
            decimals: 1,
            footer: Text("vtts đọc \(VttsNativeSpeedRow.decimal(native))× · trình phát kéo thêm \(VttsNativeSpeedRow.decimal(playbackSpeed / native))×")
        )
    }

    /// Làm tròn 1 chữ số khi lưu — như `VttsNativeSpeedRow`.
    private var maximumBinding: Binding<Double> {
        Binding(
            get: { VttsTTSService.clampedNativeSpeed(storedMaximum) },
            set: { storedMaximum = (VttsTTSService.clampedNativeSpeed($0) * 10).rounded() / 10 }
        )
    }
}
