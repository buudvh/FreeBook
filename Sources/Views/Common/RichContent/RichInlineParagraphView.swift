import SwiftUI
import UIKit

/// Đoạn chữ có **ảnh cỡ chữ** (`RichBlock.Inline.image` — smilie, icon 📹 / biểu cảm Weibo; 1.3.1275, ảnh chụp của anh Bửu:
/// icon video vẽ to cả bề ngang). Trước 1.3.1275 ảnh cỡ chữ chỉ hiện ký hiệu "☺︎".
///
/// - Ảnh tải kèm header của bài (`RichImageLoader`, giảm cỡ ngoài main), vẽ lại cao một dòng rồi ghép vào `Text` — `Text(Image(uiImage:))` vẽ đúng cỡ
///   gốc của ảnh, không co theo chữ; `renderingMode(.original)` để ảnh không bị nhuộm màu chữ. Chưa tải xong ⇒ ký hiệu ảnh mờ
///   cùng cỡ chữ; tải lỗi ⇒ bỏ.
/// - Bản dịch (chữ dịch khác gốc): ảnh đứng trước chữ đầu tiên giữ ở đầu dòng, ảnh khác dồn về cuối — bản dịch là chữ trơn của
///   cả khối, không biết ảnh nằm ở đâu trong câu dịch.
/// - Ảnh tải về mà to (cỡ **gốc** ≥ 240 × 160 px — ảnh thật lỡ nằm cạnh chữ trong `<p>`; `RichContentParser.isInTextLine` chỉ
///   đoán theo HTML) ⇒ không ghép vào dòng, vẽ khung cỡ cố định dưới đoạn (`RichRemoteImage`), chạm mở trình xem. Cỡ gốc đọc
///   ở `RichImageSizeStore` (ảnh trong bộ nhớ đã giảm cỡ).
///
/// Đoạn không có ảnh vẫn đi `Text(AttributedString)` của `RichBlockView` (giữ nguyên cách bấm link).
struct RichInlineParagraphView: View {
    let inlines: [RichBlock.Inline]
    let style: RichContentStyle
    let scale: CGFloat
    let weight: Font.Weight
    let headers: [String: String]
    let translate: (String) -> String
    let showsOriginal: Bool
    let onOpenImage: (String) -> Void

    /// Ảnh dòng đã vẽ lại theo chiều cao dòng.
    @State private var glyphs: [String: UIImage] = [:]
    /// Ảnh to — vẽ dưới đoạn.
    @State private var largeURLs: [String] = []
    @State private var failedURLs: Set<String> = []

    /// Ảnh đã từng tải mà to ⇒ vẽ khối dưới đoạn **ngay lúc dựng** (1.3.1296): hàng `LazyVStack` dựng lại trước đây mở không
    /// có khối ảnh rồi mới chèn nó vào sau lượt tải ⇒ bài nhảy cả chiều cao ảnh.
    init(inlines: [RichBlock.Inline], style: RichContentStyle, scale: CGFloat, weight: Font.Weight,
         headers: [String: String], translate: @escaping (String) -> String, showsOriginal: Bool,
         onOpenImage: @escaping (String) -> Void) {
        self.inlines = inlines
        self.style = style
        self.scale = scale
        self.weight = weight
        self.headers = headers
        self.translate = translate
        self.showsOriginal = showsOriginal
        self.onOpenImage = onOpenImage
        var known: [String] = []
        for case .image(let url) in inlines where !known.contains(url) {
            if let size = RichImageSizeStore.shared.naturalSize(for: url), Self.isLarge(size) { known.append(url) }
        }
        _largeURLs = State(initialValue: known)
    }

    /// Ảnh to (≥ 240 × 160 px) — ảnh thật lỡ nằm cạnh chữ, không ghép vào dòng.
    private static func isLarge(_ pixelSize: CGSize) -> Bool {
        pixelSize.width >= 240 && pixelSize.height >= 160
    }

    private struct LoadKey: Equatable {
        let urls: [String]
        let height: CGFloat
    }

    var body: some View {
        VStack(alignment: .leading, spacing: style.fontSize * 0.5) {
            if hasVisibleLine {
                line
                    .foregroundColor(style.textColor)
                    .lineSpacing(style.lineSpacing)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(largeURLs, id: \.self) { url in
                Button { onOpenImage(url) } label: {
                    RichRemoteImage(url: url, headers: headers)
                }
                .buttonStyle(.plain)
            }
        }
        .task(id: LoadKey(urls: imageURLs, height: glyphHeight)) { await loadImages() }
    }

    // MARK: - Dòng chữ

    private var line: Text {
        let original = RichBlock.plainText(inlines)
        let shown = showsOriginal ? original : translate(original)
        var parts: [Text] = []
        if shown == original {
            var run: [RichBlock.Inline] = []
            for inline in inlines {
                guard case .image(let url) = inline else {
                    run.append(inline)
                    continue
                }
                if !run.isEmpty {
                    parts.append(Text(RichInlineText.attributed(run, style: style, scale: scale, weight: weight)))
                    run = []
                }
                if let glyph = glyphText(url) { parts.append(glyph) }
            }
            if !run.isEmpty {
                parts.append(Text(RichInlineText.attributed(run, style: style, scale: scale, weight: weight)))
            }
        } else {
            let split = imageSplit
            parts += split.leading.compactMap { glyphText($0) }
            parts.append(Text(shown).font(style.font(scale: scale, weight: weight)))
            parts += split.trailing.compactMap { glyphText($0) }
        }
        return parts.dropFirst().reduce(parts.first ?? Text(verbatim: "")) { Text("\($0)\($1)") }
    }

    /// Ảnh trong dòng: đã vẽ lại ⇒ ảnh; đang tải ⇒ ký hiệu mờ; ảnh to / lỗi ⇒ không có.
    private func glyphText(_ url: String) -> Text? {
        if largeURLs.contains(url) || failedURLs.contains(url) { return nil }
        if let image = glyphs[url] {
            return Text(Image(uiImage: image).renderingMode(.original))
                .baselineOffset(style.uiFont(scale: scale).descender * 0.8)
        }
        return Text(Image(systemName: "photo"))
            .font(style.font(scale: scale * 0.85))
            .foregroundColor(style.secondaryColor.opacity(0.6))
    }

    /// Dòng chữ có gì để vẽ: có chữ, hoặc còn ảnh dòng chưa thành ảnh to / lỗi.
    private var hasVisibleLine: Bool {
        !RichBlock.plainText(inlines).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || imageURLs.contains { !largeURLs.contains($0) && !failedURLs.contains($0) }
    }

    /// Ảnh (theo thứ tự xuất hiện) đứng trước chữ đầu tiên / sau đó.
    private var imageSplit: (leading: [String], trailing: [String]) {
        var leading: [String] = []
        var trailing: [String] = []
        var seenText = false
        for inline in inlines {
            switch inline {
            case .image(let url):
                if seenText { trailing.append(url) } else { leading.append(url) }
            case .text(let text, _):
                if !text.trimmingCharacters(in: .whitespaces).isEmpty { seenText = true }
            case .link:
                seenText = true
            case .lineBreak:
                break
            }
        }
        return (leading, trailing)
    }

    // MARK: - Ảnh

    /// Ảnh khác nhau của đoạn, theo thứ tự.
    private var imageURLs: [String] {
        var result: [String] = []
        for case .image(let url) in inlines where !result.contains(url) {
            result.append(url)
        }
        return result
    }

    /// Chiều cao ảnh trong dòng: ~1,1 cỡ chữ.
    private var glyphHeight: CGFloat {
        (style.fontSize * scale * 1.1).rounded()
    }

    @MainActor
    private func loadImages() async {
        let height = glyphHeight
        for url in imageURLs {
            // Bản cột (ảnh nhỏ giữ nguyên cỡ) — ảnh hoá ra to thì `RichRemoteImage` dưới đoạn dùng lại đúng bản này.
            let image = await RichImageLoader.shared.image(url: url, headers: headers,
                                                           maxPixelWidth: RichImageLoader.columnPixelWidth)
            guard !Task.isCancelled else { return }
            guard let image else {
                failedURLs.insert(url)
                continue
            }
            let natural = RichImageSizeStore.shared.naturalSize(for: url) ?? RichRemoteImage.pixelSize(of: image)
            if Self.isLarge(natural) {
                if !largeURLs.contains(url) { largeURLs.append(url) }
            } else {
                glyphs[url] = Self.glyph(from: image, height: height)
            }
        }
    }

    /// Vẽ lại `image` cao `height` pt (giữ tỉ lệ, rộng tối đa 4 × cao, canh giữa theo chiều dọc), chừa 1 pt hai bên.
    private static func glyph(from image: UIImage, height: CGFloat) -> UIImage {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return image }
        let width = min(height * size.width / size.height, height * 4)
        let drawHeight = width * size.height / size.width
        return UIGraphicsImageRenderer(size: CGSize(width: width + 2, height: height)).image { _ in
            image.draw(in: CGRect(x: 1, y: (height - drawHeight) / 2, width: width, height: drawHeight))
        }
    }
}
