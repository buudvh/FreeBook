import SwiftUI

/// Vẽ một `RichBlock` (đợt C plan 2026-12-10): đoạn / tiêu đề (dịch cả khối một lượt — chữ không đổi thì giữ đậm / nghiêng /
/// link; đoạn có ảnh cỡ chữ ⇒ `RichInlineParagraphView`; môi trường có `RichTextSelectionController` ⇒ bôi đen được qua
/// `RichSelectableText`, 1.3.1286 — kể cả đoạn trong trích dẫn / danh sách), ảnh (chạm mở trình xem), lưới ảnh, trích dẫn (dài thì thu gọn
/// "Xem thêm ⌄"), danh sách, bảng (cuộn ngang), mã, kẻ ngang, video (phát tại chỗ — `RichInlineVideoView`) / âm thanh (mở
/// trình phát toàn màn), embed, thẻ link. Khối lồng (trích dẫn, danh sách) dựng lại chính view này qua `AnyView`
/// (kiểu `some View` không tự tham chiếu được).
struct RichBlockView: View {
    let block: RichBlock
    let style: RichContentStyle
    let headers: [String: String]
    /// Chữ hiển thị của một khối chữ theo cấu hình dịch (không dịch ⇒ trả nguyên văn).
    let translate: (String) -> String
    /// Chạm đúp khối ⇒ hiện chữ gốc (`RichContentView` giữ trạng thái).
    var showsOriginal = false
    /// Khoá khối cho bôi đen ⇒ Nghe và tô câu TTS (1.3.1291, cách đặt ở `ForumNewsTTSScript`); khối lồng thêm `.<j>`.
    var blockKey: String? = nil
    let onOpenURL: (String) -> Void
    let onOpenImage: (String) -> Void
    let onPlayMedia: (String) -> Void

    @State private var isExpanded = false
    /// Màn đọc diễn đàn / tin tức gắn ⇒ đoạn / tiêu đề bôi đen được (`RichSelectableText`, 1.3.1286); không có ⇒ `Text`.
    @Environment(RichTextSelectionController.self) private var textSelection: RichTextSelectionController?

    var body: some View {
        switch block {
        case .paragraph(let inlines):
            textBlock(inlines, scale: 1, weight: .regular)
        case .heading(let level, let inlines):
            textBlock(inlines, scale: [1.5, 1.35, 1.2, 1.1, 1.05, 1.0][min(max(level, 1), 6) - 1], weight: .bold)
        case .image(let url, let caption, let size):
            imageBlock(url: url, caption: caption, size: size)
        case .gallery(let urls):
            RichImageGridView(urls: urls, headers: headers, onOpenImage: onOpenImage)
        case .quote(let blocks, let foldable):
            quoteBlock(blocks, foldable: foldable)
        case .list(let ordered, let items):
            listBlock(ordered: ordered, items: items)
        case .table(let rows):
            tableBlock(rows)
        case .code(let text):
            ScrollView(.horizontal, showsIndicators: false) {
                Text(text)
                    .font(.system(size: style.fontSize * 0.85, design: .monospaced))
                    .foregroundColor(style.textColor)
                    .padding(10)
            }
            .background(style.cardColor, in: RoundedRectangle(cornerRadius: 8))
        case .rule:
            Divider()
        case .media(let kind, let src, let poster, let size):
            mediaBlock(kind: kind, src: src, poster: poster, size: size)
        case .embed(let embed):
            RichEmbedCard(embed: embed, style: style, onOpenURL: onOpenURL)
        case .linkCard(let url, let title):
            Button { onOpenURL(url) } label: {
                HStack(spacing: 8) {
                    Image(systemName: "link")
                    Text(translate(title))
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                }
                .font(style.font(scale: 0.9))
                .foregroundColor(style.linkColor)
                .padding(10)
                .background(style.cardColor, in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Chữ

    @ViewBuilder
    private func textBlock(_ inlines: [RichBlock.Inline], scale: CGFloat, weight: Font.Weight) -> some View {
        if Self.hasInlineImage(inlines) {
            RichInlineParagraphView(inlines: inlines, style: style, scale: scale, weight: weight, headers: headers,
                                    translate: translate, showsOriginal: showsOriginal, onOpenImage: onOpenImage)
        } else if let textSelection {
            let original = RichBlock.plainText(inlines)
            let shown = showsOriginal ? original : translate(original)
            let isBold = weight == .bold
            let text = shown == original
                ? RichInlineText.uiAttributed(inlines, style: style, scale: scale, isBold: isBold)
                : RichInlineText.uiPlain(shown, style: style, scale: scale, isBold: isBold)
            RichSelectableText(text: text, original: original, shown: text.string, blockKey: blockKey,
                               controller: textSelection, onOpenURL: onOpenURL)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                // Hàng danh sách canh dấu đầu dòng theo đường chân chữ dòng đầu: text view không tự báo đường này.
                .alignmentGuide(.firstTextBaseline) { _ in style.uiFont(scale: scale).ascender }
        } else {
            let original = RichBlock.plainText(inlines)
            let shown = showsOriginal ? original : translate(original)
            Group {
                if shown == original {
                    Text(RichInlineText.attributed(inlines, style: style, scale: scale, weight: weight))
                } else {
                    Text(shown).font(style.font(scale: scale, weight: weight))
                }
            }
            .foregroundColor(style.textColor)
            .lineSpacing(style.lineSpacing)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private static func hasInlineImage(_ inlines: [RichBlock.Inline]) -> Bool {
        inlines.contains { if case .image = $0 { return true } else { return false } }
    }

    // MARK: - Ảnh / media

    private func imageBlock(url: String, caption: String, size: RichBlock.MediaSize?) -> some View {
        VStack(spacing: 4) {
            Button { onOpenImage(url) } label: {
                RichRemoteImage(url: url, headers: headers, declaredSize: size.map { CGSize(width: $0.width, height: $0.height) }, limitsToNaturalSize: true)
            }
            .buttonStyle(.plain)
            if !caption.isEmpty {
                Text(translate(caption))
                    .font(style.font(scale: 0.8))
                    .foregroundColor(style.secondaryColor)
                    .multilineTextAlignment(.center)
            }
        }
    }

    /// Video phát tại chỗ (`RichInlineVideoView`, 1.3.1275); âm thanh vẫn mở trình phát toàn màn qua `onPlayMedia`.
    @ViewBuilder
    private func mediaBlock(kind: RichBlock.MediaKind, src: String, poster: String, size: RichBlock.MediaSize?) -> some View {
        if kind == .video {
            RichInlineVideoView(src: src, poster: poster, headers: headers, declaredSize: size.map { CGSize(width: $0.width, height: $0.height) })
        } else {
            Button { onPlayMedia(src) } label: {
                HStack(spacing: 8) {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 28))
                    Text("Âm thanh")
                        .font(style.font(scale: 0.9))
                    Spacer(minLength: 0)
                }
                .foregroundColor(style.linkColor)
                .padding(10)
                .background(style.cardColor, in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Phát âm thanh")
        }
    }

    // MARK: - Khối lồng

    private func nested(_ block: RichBlock, key suffix: String) -> AnyView {
        AnyView(RichBlockView(block: block, style: style, headers: headers, translate: translate,
                              showsOriginal: showsOriginal, blockKey: blockKey.map { "\($0).\(suffix)" },
                              onOpenURL: onOpenURL, onOpenImage: onOpenImage, onPlayMedia: onPlayMedia))
    }

    private func quoteBlock(_ blocks: [RichBlock], foldable: Bool) -> some View {
        let folded = foldable && !isExpanded
        return HStack(alignment: .top, spacing: 10) {
            Rectangle()
                .fill(style.secondaryColor.opacity(0.5))
                .frame(width: 3)
            VStack(alignment: .leading, spacing: style.fontSize * 0.5) {
                ForEach(Array(blocks.enumerated()), id: \.offset) { index, inner in nested(inner, key: "\(index)") }
            }
            .frame(maxHeight: folded ? style.fontSize * 6 : nil, alignment: .top)
            .clipped()
            .overlay(alignment: .bottomLeading) {
                if foldable {
                    Button(isExpanded ? "Thu gọn ⌃" : "Xem thêm ⌄") {
                        withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
                    }
                    .font(style.font(scale: 0.8, weight: .semibold))
                    .foregroundColor(style.linkColor)
                    .padding(.horizontal, 6)
                    .background(style.cardColor)
                    .offset(y: isExpanded ? 22 : 0)
                }
            }
            .padding(.bottom, foldable && isExpanded ? 22 : 0)
        }
        .padding(8)
        .background(style.cardColor.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
    }

    private func listBlock(ordered: Bool, items: [[RichBlock]]) -> some View {
        VStack(alignment: .leading, spacing: style.fontSize * 0.35) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(ordered ? "\(index + 1)." : "•")
                        .font(style.font())
                        .foregroundColor(style.secondaryColor)
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(item.enumerated()), id: \.offset) { innerIndex, inner in
                            nested(inner, key: "\(index).\(innerIndex)")
                        }
                    }
                }
            }
        }
    }

    private func tableBlock(_ rows: [[String]]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            Text(translate(cell))
                                .font(style.font(scale: 0.85, weight: rowIndex == 0 ? .semibold : .regular))
                                .foregroundColor(style.textColor)
                                .padding(6)
                                .frame(minWidth: 60, alignment: .leading)
                                .border(style.secondaryColor.opacity(0.3), width: 0.5)
                        }
                    }
                }
            }
        }
    }
}
