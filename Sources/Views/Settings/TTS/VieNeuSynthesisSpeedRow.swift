import SwiftUI

/// Hàng **"Tốc độ tổng hợp"** của VieNeu Nano ở mục Tốc độ — dùng chung Cài đặt TTS kiểu thẻ (`TTSSettingsView+VieNeu`) và
/// màn Giọng dự phòng (1.3.961 dùng chung; 2026-12-05 đổi sang thanh `TTSSettingsSliderRow`). Khoá
/// `VieNeuSynthesisPolicy.synthesisSpeedKey`, dải `synthesisSpeedRange`, bước 0,05.
///
/// Khác thanh Tốc độ ở chỗ: giá trị này **đưa vào model** (`secs = exp(log_s)/speed`), không phải tăng tốc lúc phát. Tốc
/// độ nghe = **tích** hai thanh, nên bắt buộc phải hiện tích đó — nếu không, kéo thanh này lên 1,8× trong khi thanh Tốc độ
/// đang 1,8× sẽ thành **3,24×** mà người dùng không hề hay biết. Dòng "Nghe thực tế X×" luôn có mặt dưới thanh (hàng không
/// đổi chiều cao), đổi cam khi vượt 2,0×.
struct VieNeuSynthesisSpeedRow: View {
    @Binding var synthesisSpeed: Double
    /// Tốc độ phát đi kèm (thanh Tốc độ nghe của màn đang mở) — chỉ để tính "Nghe thực tế".
    let playbackSpeed: Double
    /// Sau khi lưu giá trị mới (Cài đặt TTS bỏ phần đệm đã tổng hợp ở tốc độ cũ; màn Giọng dự phòng không truyền).
    var onSaved: () -> Void = {}

    /// Giải thích sau nút "?" của mục Tốc độ khi trình đọc (hoặc giọng dự phòng) là VieNeu.
    static let helpParagraphs: [LocalizedStringKey] = [
        "Turbo luôn tổng hợp ở tốc độ gốc, tốc độ nghe chỉnh bằng thanh Tốc độ. Turbo theo kịp tới khoảng 2,0×. Giọng Nano có thêm Tốc độ tổng hợp.",
        "**Tốc độ tổng hợp (Nano)**: model nói nhanh hơn, máy mát hơn. 1,15× ít lặp chữ nhất, quá 1,25× mất chữ. Tốc độ nghe thực tế = tốc độ tổng hợp × Tốc độ."
    ]

    var body: some View {
        let effective = synthesisSpeed * playbackSpeed
        // `.orange` là màu cảnh báo literal có chủ ý: màu nhấn do người dùng chọn có thể chính là cam.
        let effectiveText = Text(TTSSettingsSliderRow.multiplierText(effective, decimals: 2))
            .foregroundColor(effective > 2.0 ? .orange : .secondary)
        TTSSettingsSliderRow(
            "Tốc độ tổng hợp",
            value: $synthesisSpeed,
            range: VieNeuSynthesisPolicy.synthesisSpeedRange,
            step: 0.05,
            decimals: 2,
            footer: Text("Nghe thực tế ") + effectiveText
        )
        .onChange(of: synthesisSpeed) { _, newValue in
            Self.store(newValue)
            onSaved()
        }
    }

    /// Lưu tốc độ tổng hợp. Bước 0,05 cộng dồn số thực ra kiểu 1.1500000000000001 ⇒ làm tròn 2 chữ số khi lưu (1.3.502).
    static func store(_ value: Double) {
        UserDefaults.standard.set((value * 100).rounded() / 100, forKey: VieNeuSynthesisPolicy.synthesisSpeedKey)
    }
}
