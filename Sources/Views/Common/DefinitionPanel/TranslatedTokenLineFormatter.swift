import Foundation

/// Dựng **hàng nghĩa viết liền** từ token đã dịch (anh Bửu duyệt mockup https://claude.ai/artifact/24mDqWGaNdV3azNwJ2DYFX,
/// 2026-12-05: "đừng tách riêng các token rời ra như vậy, hãy hiển thị như câu bình thường") — bộ chuyển thuần cho
/// `TranslatedTokenLine` (panel Dịch, Xoá từ rác, Sửa từ).
///
/// Luật nối:
/// - Hai token cách nhau **một dấu cách**, như văn bản.
/// - Dấu câu Trung đổi sang dấu thường như bản dịch (`TranslationPunctuationMapper`, bỏ khoảng trắng hai đầu): `，` → `,`.
/// - Dấu đóng (`, . ! ? : ; ) ” 」…`) dính vào chữ đứng trước; dấu mở (`( “ 「 【…`) dính vào chữ đứng sau.
/// - Token nghĩa rỗng (từ điển cho nghĩa trống, vd 的 = "") **không chiếm chỗ**; khi chỉ chọn mỗi nó thì hàng vẽ một vạch
///   dọc hẹp đúng chỗ của nó (`markerSlot`).
/// - Chữ của token giữ đúng như từ điển — không tự viết hoa đầu câu.
enum TranslatedTokenLineFormatter {
    struct Segment: Identifiable {
        let token: TranslationWordToken
        /// Chữ hiện ra (dấu câu đã đổi); không bao giờ rỗng.
        let text: String
        /// Có một dấu cách đứng trước chữ này.
        let hasLeadingSpace: Bool
        let isSelected: Bool
        /// Dấu cách đứng trước thuộc dải tô (token trước và token này cùng được chọn).
        let isLeadingSpaceSelected: Bool
        /// Vạch của token nghĩa rỗng đang được chọn một mình nằm ở chỗ dấu cách / đầu chữ này.
        let carriesMarker: Bool

        var id: UUID { token.id }
    }

    struct Line {
        let segments: [Segment]
        /// Token nghĩa rỗng được chọn một mình mà không có chữ nào đứng sau ⇒ vạch vẽ ở cuối hàng.
        let trailingMarker: Bool
        /// Token để cuộn tới: chữ đầu của dải tô, hoặc chữ mang vạch.
        let scrollTargetId: UUID?
    }

    static func line(for tokens: [TranslationWordToken], selection: NSRange) -> Line {
        let selectedFlags = tokens.map { overlaps($0, selection) }
        let anyVisibleSelected = tokens.indices.contains { selectedFlags[$0] && !displayText(tokens[$0]).isEmpty }
        let loneEmptySelected = !anyVisibleSelected && selectedFlags.contains(true)

        var segments: [Segment] = []
        var previousText: String?
        var previousSelected = false
        var pendingMarker = false
        for (index, token) in tokens.enumerated() {
            let text = displayText(token)
            guard !text.isEmpty else {
                if loneEmptySelected && selectedFlags[index] { pendingMarker = true }
                continue
            }
            let leadingSpace = previousText.map { needsSpace(after: $0, before: text) } ?? false
            let selected = selectedFlags[index]
            segments.append(Segment(
                token: token,
                text: text,
                hasLeadingSpace: leadingSpace,
                isSelected: selected,
                isLeadingSpaceSelected: leadingSpace && selected && previousSelected,
                carriesMarker: pendingMarker
            ))
            pendingMarker = false
            previousText = text
            previousSelected = selected
        }
        let target = segments.first(where: { $0.isSelected || $0.carriesMarker })?.id
        return Line(segments: segments, trailingMarker: pendingMarker, scrollTargetId: target)
    }

    /// Nghĩa token đã đổi dấu câu, bỏ khoảng trắng hai đầu (`。` → `.`).
    static func displayText(_ token: TranslationWordToken) -> String {
        TranslationPunctuationMapper.apply(to: token.translatedText).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func overlaps(_ token: TranslationWordToken, _ selection: NSRange) -> Bool {
        token.originalOffset < selection.location + selection.length
            && token.originalOffset + token.originalLength > selection.location
    }

    /// Ký tự đứng đầu thì dính vào chữ trước (không có dấu cách phía trước).
    private static let closingCharacters: Set<Character> = [
        ",", ".", "!", "?", ":", ";", ")", "]", "}", "~", "”", "’", "」", "』", "】", "》", "〉", "）", "］", "｝"
    ]
    /// Ký tự đứng cuối thì dính vào chữ sau (không có dấu cách phía sau).
    private static let openingCharacters: Set<Character> = [
        "(", "[", "{", "“", "‘", "「", "『", "【", "《", "〈", "（", "［", "｛"
    ]

    private static func needsSpace(after previous: String, before text: String) -> Bool {
        if let first = text.first, closingCharacters.contains(first) { return false }
        if let last = previous.last, openingCharacters.contains(last) { return false }
        return true
    }
}
