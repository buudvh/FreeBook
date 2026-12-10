import SwiftUI

/// Đoạn chữ có định dạng (`RichBlock.Inline`) ⇒ `AttributedString` cho `Text`: đậm / nghiêng / mã / gạch, link màu nhấn
/// (chạm ⇒ `openURL` của môi trường — `RichContentView` chuyển sang trình duyệt trong app), xuống dòng. Ảnh cỡ chữ (smilie)
/// ⇒ ký hiệu mặt cười — chỉ còn là đường lùi: đoạn có ảnh vẽ bằng `RichInlineParagraphView` (ảnh thật, 1.3.1275).
enum RichInlineText {
    static func attributed(_ inlines: [RichBlock.Inline], style: RichContentStyle, scale: CGFloat = 1,
                           weight: Font.Weight = .regular) -> AttributedString {
        var result = AttributedString()
        for inline in inlines {
            switch inline {
            case .text(let text, let textStyle):
                var piece = AttributedString(text)
                piece.font = font(for: textStyle, style: style, scale: scale, weight: weight)
                if textStyle.contains(.strike) { piece.strikethroughStyle = .single }
                if textStyle.contains(.code) { piece.backgroundColor = style.cardColor }
                result += piece
            case .link(let text, let url):
                var piece = AttributedString(text)
                piece.font = style.font(scale: scale, weight: weight)
                piece.foregroundColor = style.linkColor
                piece.underlineStyle = .single
                piece.link = URL(string: url)
                result += piece
            case .image:
                var piece = AttributedString("☺︎")
                piece.foregroundColor = style.secondaryColor
                result += piece
            case .lineBreak:
                result += AttributedString("\n")
            }
        }
        return result
    }

    private static func font(for textStyle: RichBlock.Style, style: RichContentStyle, scale: CGFloat,
                             weight: Font.Weight) -> Font {
        if textStyle.contains(.code) {
            return .system(size: style.fontSize * scale * 0.9, design: .monospaced)
        }
        var font = style.font(scale: scale, weight: textStyle.contains(.bold) ? .bold : weight)
        if textStyle.contains(.italic) { font = font.italic() }
        return font
    }
}
