import UIKit

/// Vệt **câu TTS đang đọc** trong nội dung diễn đàn / tin tức (1.3.1291, anh Bửu chọn "Tô câu như Reader"; plan
/// `Docs/Plans/2026-12-11-plan-forum-news-tts.md`).
///
/// - Tô thẳng trên `textStorage` của `RichSelectableText` (UIKit), **không** qua trạng thái SwiftUI ⇒ mỗi câu đổi không làm
///   danh sách bài vẽ lại (bài học `ReaderTTSHighlightReader` 1.3.513 của Reader).
/// - Khối chữ đăng ký theo khoá (`ForumNewsTTSScript`) lúc dựng / đổi chữ, gỡ khi SwiftUI bỏ view; vệt đặt lúc khối chưa
///   hiện thì tô khi nó đăng ký (cuộn tới).
/// - `target` do `ForumNewsTTSFollower` đặt từ `TTSManager.playbackSnapshot`; vùng trong khối tính ở khối
///   (`RichSelectableText.Coordinator.applyTTSHighlight`): dòng con `segment`, chữ TTS khác chữ đang hiện ⇒ tô cả dòng con.
@MainActor
final class RichTTSHighlightCenter {
    struct Target: Equatable {
        let blockKey: String
        /// Thứ tự dòng con trong khối (tách theo "\n").
        let segment: Int
        /// Vùng câu trên chữ TTS của dòng (`TTSPlaybackSnapshot.highlightRange`); `nil` = đang chuẩn bị ⇒ tô nhạt cả dòng.
        let range: NSRange?
        /// Chữ TTS đang đọc của dòng (`TTSManager.spokenLineText`).
        let spokenText: String?
    }

    struct Style {
        var color: UIColor
        var textColor: UIColor?

        /// Vệt nhạt (đang chuẩn bị / chữ lệch) — nửa độ đậm của vệt câu.
        var faintColor: UIColor { color.withAlphaComponent(color.cgColor.alpha * 0.5) }
    }

    static let shared = RichTTSHighlightCenter()

    private final class WeakBlock {
        weak var value: RichSelectableText.Coordinator?
        init(_ value: RichSelectableText.Coordinator) { self.value = value }
    }

    private(set) var target: Target?
    private(set) var style = Style(color: UIColor.systemYellow.withAlphaComponent(0.35), textColor: nil)
    private var blocks: [String: WeakBlock] = [:]

    private init() {}

    func setStyle(_ style: Style) {
        self.style = style
        if let target { blocks[target.blockKey]?.value?.applyTTSHighlight(target, style: style) }
    }

    /// Vệt mới (`nil` = bỏ vệt): gỡ ở khối cũ, tô khối mới nếu đang hiện.
    func setTarget(_ newTarget: Target?) {
        guard newTarget != target else { return }
        if let old = target, old.blockKey != newTarget?.blockKey {
            blocks[old.blockKey]?.value?.applyTTSHighlight(nil, style: style)
        }
        target = newTarget
        if let newTarget { blocks[newTarget.blockKey]?.value?.applyTTSHighlight(newTarget, style: style) }
    }

    /// Khối `key` vừa dựng / đổi chữ ⇒ đăng ký và tô lại nếu nó là khối đang đọc.
    func register(_ block: RichSelectableText.Coordinator, key: String) {
        if blocks[key]?.value !== block { blocks[key] = WeakBlock(block) }
        block.applyTTSHighlight(target?.blockKey == key ? target : nil, style: style)
    }

    func unregister(_ block: RichSelectableText.Coordinator, key: String) {
        guard blocks[key]?.value === block else { return }
        blocks[key] = nil
    }
}
