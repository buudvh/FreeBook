import SwiftUI

/// Kiểu chữ / màu của `RichContentView` — màn đọc diễn đàn / tin tức dựng từ **cài đặt chữ của Reader** (hợp đồng vbook:
/// "the reader's text settings apply to the reading screens"): cỡ, giãn dòng, phông, nền.
struct RichContentStyle {
    var fontSize: CGFloat = 18
    var lineSpacing: CGFloat = 8
    /// Tên phông (`ReaderFontFamily.fontName`); `nil` ⇒ phông hệ thống.
    var fontName: String?
    var textColor: Color = .primary
    var secondaryColor: Color = .secondary
    /// Nền thẻ (trích dẫn, mã, embed) — đậm hơn nền đọc một chút.
    var cardColor: Color = Color(UIColor.secondarySystemBackground)
    var linkColor: Color = .accentColor

    func font(scale: CGFloat = 1, weight: Font.Weight = .regular) -> Font {
        let size = fontSize * scale
        if let fontName {
            return Font.custom(fontName, size: size).weight(weight)
        }
        return .system(size: size, weight: weight)
    }

    func uiFont(scale: CGFloat = 1) -> UIFont {
        let size = fontSize * scale
        if let fontName, let font = UIFont(name: fontName, size: size) { return font }
        return .systemFont(ofSize: size)
    }
}
