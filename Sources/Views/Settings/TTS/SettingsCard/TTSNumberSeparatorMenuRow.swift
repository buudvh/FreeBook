import SwiftUI

/// Hàng **"Ngắt cụm số"** của mục Phát âm (Cài đặt TTS kiểu thẻ, 2026-12-05, mockup anh Bửu duyệt; thay Picker "Chế độ ngắt
/// số" + chú thích của mục "Tiền Xử Lý Số Rời Rạc" cũ). Menu giữ nhãn đầy đủ của `TTSNumberSeparatorMode.displayName`, cuối
/// hàng chữ ngắn để hàng luôn một dòng.
///
/// Lưu bằng `@AppStorage` cùng khoá `TTSNumberSeparatorMode.userDefaultsKey` (không dấu chấm) ⇒ chọn xong là hàng vẽ lại;
/// `Binding` đọc / ghi thẳng `UserDefaults` thì không ai báo đổi.
struct TTSNumberSeparatorMenuRow: View {
    @AppStorage(TTSNumberSeparatorMode.userDefaultsKey) private var storedMode = TTSNumberSeparatorMode.all.rawValue

    /// Đoạn giải thích sau nút "?" của mục chứa hàng này (chữ của chú thích cũ).
    static let helpParagraph: LocalizedStringKey =
        "**Ngắt cụm số**: tự động chèn dấu ngắt giữa các cụm số như '10 1000' hoặc '10-1000' để tránh TTS đọc ghép thành một số liền."

    var body: some View {
        TTSSettingsMenuRow(
            "Ngắt cụm số",
            icon: .glyph("1·0"),
            selection: modeBinding,
            options: TTSNumberSeparatorMode.allCases,
            optionTitle: { $0.displayName },
            valueText: Self.shortTitle
        )
    }

    /// Giá trị lạ / chưa lưu ⇒ `.all`, như `TTSNumberSeparatorMode.current`.
    private var modeBinding: Binding<TTSNumberSeparatorMode> {
        Binding(
            get: { TTSNumberSeparatorMode(rawValue: storedMode) ?? .all },
            set: { storedMode = $0.rawValue }
        )
    }

    private static func shortTitle(_ mode: TTSNumberSeparatorMode) -> String {
        switch mode {
        case .all: return "Tất cả cặp số"
        case .smart: return "Thông minh"
        case .fourDigits: return "Từ 4 chữ số"
        case .off: return "Tắt"
        }
    }
}
