import SwiftUI

/// Hàng **"Tự đọc nhanh tối đa"** của mục Tốc độ khi trình đọc là vtts (1.3.1037, anh Bửu duyệt mockup) — dùng chung Cài đặt
/// TTS kiểu thẻ và màn Giọng dự phòng (2026-12-05; thay hàng Stepper + Slider `VttsNativeSpeedRow` cũ). Khoá
/// `TTSManager.VttsSettings.nativeSpeedMaxKey`, dải `VttsTTSService.nativeSpeedRange`, bước 0,1.
///
/// Thanh **Tốc độ nghe** vẫn là tốc độ nghe. vtts tự tạo tiếng nhanh tới mức này (`TTSManager.vttsSynthesisSpeed`), phần còn
/// lại để trình phát kéo (`localPlaybackRate` / `remotePlaybackRate`). Dòng số "vtts đọc X · trình phát kéo thêm Y" luôn có
/// mặt dưới thanh; giải thích ở nút "?" của mục (`helpParagraphs`).
///
/// Lưu bằng `@AppStorage` (khoá không dấu chấm) ⇒ nút ↺ của mục xoá khoá (`VttsSettings.resetNativeSpeedMax`) là hàng tự
/// cập nhật. Đổi giá trị không tự bỏ tiếng đã tạo: giá trị nằm trong `TTSSettingsSnapshot` (trình đọc chính) và fingerprint
/// giọng dự phòng ⇒ đóng Cài đặt là dựng lại đoạn, như khi đổi tốc độ.
struct VttsNativeSpeedSliderRow: View {
    /// Tốc độ nghe (thanh Tốc độ nghe của màn đang mở) — chỉ để tính dòng số bên dưới.
    let playbackSpeed: Double

    @AppStorage(TTSManager.VttsSettings.nativeSpeedMaxKey)
    private var storedMaximum = TTSManager.VttsSettings.defaultNativeSpeedMax

    /// Giải thích sau nút "?" của mục Tốc độ khi chọn vtts (Cài đặt TTS và màn Giọng dự phòng).
    static let helpParagraphs: [LocalizedStringKey] = [
        "**Tốc độ** là tốc độ anh nghe. **vtts tự đọc nhanh tối đa**: vtts tự tạo tiếng nhanh tới mức này, phần còn lại để trình phát kéo nhanh.",
        "Tự đọc nhanh nhiều: không có tiếng \"vụt\" ở chỗ nối, nhưng âm điệu khác, kém rõ lời và dễ rè. Để trình phát kéo nhiều (mặc định 1,0x = trình phát kéo cả): rõ lời hơn, có thể có tiếng \"vụt\". Lưu riêng cho vtts, chung với giọng dự phòng."
    ]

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
            footer: Text("vtts đọc \(Self.decimal(native))× · trình phát kéo thêm \(Self.decimal(playbackSpeed / native))×")
        )
    }

    /// Bước 0,1 cộng dồn số thực ra kiểu 1.4000000000000001 ⇒ làm tròn 1 chữ số khi lưu.
    private var maximumBinding: Binding<Double> {
        Binding(
            get: { VttsTTSService.clampedNativeSpeed(storedMaximum) },
            set: { storedMaximum = (VttsTTSService.clampedNativeSpeed($0) * 10).rounded() / 10 }
        )
    }

    /// "1,29" — dấu phẩy thập phân như chữ trong mockup.
    static func decimal(_ value: Double) -> String {
        String(format: "%.2f", value).replacingOccurrences(of: ".", with: ",")
    }
}
