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

    // MARK: - UIKit (khối chữ bôi đen được — `RichSelectableText`, 1.3.1286)

    /// Như `attributed` nhưng cho `UITextView`: phông UIKit cùng cỡ / phông với bản SwiftUI, link mang `.link` (màu theo
    /// tint của text view) + gạch chân, giãn dòng `style.lineSpacing`.
    static func uiAttributed(_ inlines: [RichBlock.Inline], style: RichContentStyle, scale: CGFloat = 1,
                             isBold: Bool = false) -> NSAttributedString {
        let result = NSMutableAttributedString()
        for inline in inlines {
            switch inline {
            case .text(let text, let textStyle):
                var attributes = uiBaseAttributes(style: style, font: uiFont(for: textStyle, style: style, scale: scale,
                                                                             isBold: isBold))
                if textStyle.contains(.strike) { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
                if textStyle.contains(.code) { attributes[.backgroundColor] = UIColor(style.cardColor) }
                result.append(NSAttributedString(string: text, attributes: attributes))
            case .link(let text, let url):
                var attributes = uiBaseAttributes(style: style, font: uiFont(for: [], style: style, scale: scale,
                                                                             isBold: isBold))
                attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
                if let link = URL(string: url) { attributes[.link] = link }
                result.append(NSAttributedString(string: text, attributes: attributes))
            case .image:
                var attributes = uiBaseAttributes(style: style, font: uiFont(for: [], style: style, scale: scale,
                                                                             isBold: isBold))
                attributes[.foregroundColor] = UIColor(style.secondaryColor)
                result.append(NSAttributedString(string: "☺︎", attributes: attributes))
            case .lineBreak:
                result.append(NSAttributedString(string: "\n", attributes: uiBaseAttributes(
                    style: style, font: uiFont(for: [], style: style, scale: scale, isBold: isBold)
                )))
            }
        }
        return result
    }

    /// Chữ trơn (bản dịch / chữ đã chuyển của khối) cho `UITextView`.
    static func uiPlain(_ text: String, style: RichContentStyle, scale: CGFloat = 1,
                        isBold: Bool = false) -> NSAttributedString {
        NSAttributedString(string: text, attributes: uiBaseAttributes(
            style: style, font: uiFont(for: [], style: style, scale: scale, isBold: isBold)
        ))
    }

    private static func uiBaseAttributes(style: RichContentStyle, font: UIFont) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = style.lineSpacing
        return [.font: font, .foregroundColor: UIColor(style.textColor), .paragraphStyle: paragraph]
    }

    private static func uiFont(for textStyle: RichBlock.Style, style: RichContentStyle, scale: CGFloat,
                               isBold: Bool) -> UIFont {
        if textStyle.contains(.code) {
            return .monospacedSystemFont(ofSize: style.fontSize * scale * 0.9, weight: .regular)
        }
        let base = style.uiFont(scale: scale)
        var traits: UIFontDescriptor.SymbolicTraits = []
        if isBold || textStyle.contains(.bold) { traits.insert(.traitBold) }
        if textStyle.contains(.italic) { traits.insert(.traitItalic) }
        guard !traits.isEmpty,
              let descriptor = base.fontDescriptor.withSymbolicTraits(base.fontDescriptor.symbolicTraits.union(traits))
        else { return base }
        return UIFont(descriptor: descriptor, size: base.pointSize)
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
