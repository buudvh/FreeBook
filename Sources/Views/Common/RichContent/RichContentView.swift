import SwiftUI

/// Nội dung HTML / Markdown đã tách khối của bài báo / bài trả lời diễn đàn (plan `2026-12-10-plan-forum-news-extension.md`
/// đợt C, anh Bửu chọn "bộ vẽ gốc SwiftUI"): các `RichBlockView` xếp dọc, chữ theo `RichContentStyle` (cài đặt chữ Reader),
/// dịch từng khối qua `translate`; **chạm đúp** một khối ⇒ đổi chữ gốc / bản dịch của khối đó (1.3.1286 — trước là nhấn
/// giữ; nhấn giữ nay để bôi đen, `RichSelectableText`). Link trong chữ mở bằng `onOpenURL` (màn gọi mở trình duyệt trong app).
struct RichContentView: View {
    let blocks: [RichBlock]
    let style: RichContentStyle
    var headers: [String: String] = [:]
    var translate: (String) -> String = { $0 }
    /// Tiền tố khoá khối (id bài) — `"<tiền tố>#<i>"` cho khối thứ i (`ForumNewsTTSScript`, tô câu TTS); `nil` = không khoá.
    var blockKeyPrefix: String? = nil
    let onOpenURL: (String) -> Void
    let onOpenImage: (String) -> Void
    let onPlayMedia: (String) -> Void

    @State private var originalBlocks: Set<Int> = []

    var body: some View {
        VStack(alignment: .leading, spacing: style.fontSize * 0.7) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                RichBlockView(
                    block: block,
                    style: style,
                    headers: headers,
                    translate: translate,
                    showsOriginal: originalBlocks.contains(index),
                    blockKey: blockKeyPrefix.map { "\($0)#\(index)" },
                    onOpenURL: onOpenURL,
                    onOpenImage: onOpenImage,
                    onPlayMedia: onPlayMedia
                )
                .modifier(OriginalToggle(isEnabled: Self.isTextBlock(block)) {
                    if originalBlocks.contains(index) {
                        originalBlocks.remove(index)
                    } else {
                        originalBlocks.insert(index)
                    }
                })
            }
        }
        .environment(\.openURL, OpenURLAction { url in
            onOpenURL(url.absoluteString)
            return .handled
        })
    }

    /// Khối có chữ để đổi gốc / bản dịch (cũng dùng ở hàng khối của chủ đề dàn phẳng — `ForumThreadContentView`).
    static func isTextBlock(_ block: RichBlock) -> Bool {
        switch block {
        case .paragraph, .heading, .quote, .list, .table, .linkCard: return true
        case .image, .code, .rule, .media, .embed, .gallery: return false
        }
    }

    /// Chạm đúp đổi gốc / bản dịch (1.3.1286, anh Bửu duyệt — nhấn giữ nhường cho bôi đen) — **chỉ** gắn cho khối chữ
    /// (1.3.1275): cử chỉ nằm trên khối video phát tại chỗ sẽ đè lên nút của trình phát. Dùng chung với màn bài báo
    /// (`NewsArticleContentView`). Chạm một lần vẫn tới cử chỉ ẩn / hiện header của màn (SwiftUI chờ chạm đúp hụt rồi mới
    /// chuyển lên cha).
    struct OriginalToggle: ViewModifier {
        let isEnabled: Bool
        let action: () -> Void

        @ViewBuilder
        func body(content: Content) -> some View {
            if isEnabled {
                content
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2, perform: action)
            } else {
                content
            }
        }
    }
}
