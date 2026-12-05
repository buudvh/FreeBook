import SwiftUI

/// Công tắc **"Chuẩn hóa cách đọc số"** — **một** công tắc chung cho mọi trình đọc offline (NghiTTS, VieNeu Nano / Turbo,
/// vtts), giữ khoá cũ `preprocessorNumericNormalizationEnabled` (thiếu = bật). Trước đây nằm ở Cấu hình NghiTTS mà âm thầm
/// điều khiển cả VieNeu; nay `OfflineTTSTextPipeline` đọc nó cho cả ba trình đọc (luật `VietnameseReadingRule` có
/// `isNumeric`). vtts tắt ⇒ bỏ các luật Swift, runtime C vẫn tự đọc số đếm / ngày / giờ.
///
/// Đặt **bên trong** một `Section` "Phát âm": Cài đặt TTS (khi trình đọc là offline) và màn Giọng dự phòng — cả hai kiểu thẻ
/// nên nhãn luôn có ô icon "123" (2026-12-05; tham số `showsIcon` đã bỏ). Đổi giá trị ⇒
/// `TTSSettingsSnapshot.numericNormalization` khác ⇒ đóng Cài đặt là dựng lại đoạn (cả khi giá trị đổi từ màn Giọng dự phòng).
struct TTSNumericNormalizationRow: View {
    @AppStorage(PreprocessorSettingKey.numericNormalizationEnabled) private var isOn = true

    var body: some View {
        Toggle(isOn: $isOn) {
            TTSSettingsIconLabel("Chuẩn hóa cách đọc số", icon: .glyph("123"))
        }
            .onChange(of: isOn) { _, newValue in
                AppLogger.shared.log("[TTSSettings] Chuẩn hóa cách đọc số (mọi trình đọc offline): \(newValue ? "bật" : "tắt")")
            }
    }

    /// Giải thích sau nút "?" của tiêu đề mục chứa hàng này.
    static let helpParagraphs: [LocalizedStringKey] = [
        "**Chuẩn hóa cách đọc số**: một công tắc chung cho mọi trình đọc offline (NghiTTS, VieNeu, vtts). Bật thì chữ số, ngày tháng, giờ, tiền, đơn vị, số La Mã, số thứ tự… được đổi thành chữ trước khi đọc: \"8/1999\" → \"tháng tám năm một nghìn chín trăm chín mươi chín\", \"thứ 1\" → \"thứ nhất\", \"Chương IV\" → \"chương bốn\".",
        "vtts tự đọc số đếm, ngày, giờ, phần trăm. Với vtts công tắc chỉ bật / tắt phần app đọc thêm (số thứ tự, số La Mã, tháng / năm, khoảng ngày, đơn vị, tiền), và chỉ trong câu tiếng Việt."
    ]
}
