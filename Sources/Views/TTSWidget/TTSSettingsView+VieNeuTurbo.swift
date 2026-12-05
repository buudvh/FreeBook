import SwiftUI

/// Phần **VieNeu Turbo** của màn Cài đặt TTS: model hiệu lực và dòng dưới thanh "Tốc độ nghe" khi giọng đang chọn là Turbo.
/// Giọng (cả Nano lẫn Turbo) chọn ở sheet chọn giọng từ 1.3.900.
///
/// Bên trong vẫn là `tool == "vieneu"`: model là phần của giọng đang chọn (`VieNeuVoiceSelection`).
extension TTSSettingsView {
    /// Turbo đang là trình đọc (model **hiệu lực**, đã xét máy có đủ file).
    var isVieNeuTurboSelected: Bool {
        ttsManager.tool == "vieneu" && VieNeuModelChoice.current == .turbo
    }

    /// Dòng dưới thanh "Tốc độ nghe" khi giọng là Turbo (Cài đặt TTS kiểu thẻ, 2026-12-05): **luôn** có mặt — thường là
    /// "Turbo theo kịp tới khoảng 2,0×", vượt mức thì đổi tại chỗ thành cảnh báo cam (hàng không đổi chiều cao). Giải thích
    /// (Turbo không có tốc độ tổng hợp) nằm sau nút "?" của mục.
    var vieNeuTurboSpeedFooter: Text {
        let limit = VieNeuTurboTTSService.realtimeSpeedLimit
        // `+ 0.001`: bước 0,1 cộng dồn số thực ra kiểu 2.0000000000000004 — không được tính là vượt mức.
        guard ttsManager.speed > limit + 0.001 else {
            return Text("Turbo theo kịp tới khoảng \(Self.speedText(limit))×")
        }
        // `.orange` literal có chủ ý (như cảnh báo tốc độ nghe của Nano): màu nhấn do người dùng chọn có thể là cam.
        return Text("\(Image(systemName: "exclamationmark.triangle.fill")) Quá \(Self.speedText(limit))× Turbo có thể hụt tiếng, nhất là khi máy nóng")
            .foregroundColor(.orange)
    }

    /// "1,6" — dấu phẩy thập phân như chữ trong mockup.
    static func speedText(_ value: Double) -> String {
        String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }
}
