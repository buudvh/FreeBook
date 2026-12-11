import SwiftUI
import UIKit

/// Vùng bôi đen đang có trong nội dung của màn đọc diễn đàn / tin tức (1.3.1286, anh Bửu: "thêm các option bôi đen của
/// reader cho tin tức/diễn đàn"). Màn đọc giữ một bộ và gắn vào môi trường; mỗi khối chữ (`RichSelectableText`) báo vùng
/// chọn của nó lên đây, bong bóng hành động (`ForumNewsSelectionMenu`) đọc `selection`.
///
/// - Mỗi lúc **một** vùng chọn: khối khác bắt đầu bôi đen ⇒ bỏ bôi đen ở khối cũ (text view không tự bỏ chọn lẫn nhau).
/// - Chỉ `selection` được theo dõi, và chỉ bong bóng đọc nó ⇒ bôi đen không làm danh sách bài vẽ lại.
/// - Không có bộ này trong môi trường (`RichBlockView` ở chỗ khác) ⇒ khối chữ vẽ bằng `Text` như cũ, không bôi đen được.
@MainActor
@Observable
final class RichTextSelectionController {
    /// Một vùng bôi đen: chữ gốc + chữ đang hiện của khối, vùng chọn trên chữ đang hiện, khung dọc theo toạ độ màn.
    struct Selection: Equatable {
        /// Chữ thô của khối (chưa phồn → giản, chưa dịch).
        let original: String
        /// Chữ đang hiện trong khối (bản dịch, chữ đã chuyển hoặc chữ gốc khi đang xem gốc).
        let shown: String
        /// Khoá khối (`ForumNewsTTSScript`) — ô Nghe tìm dòng TTS theo nó.
        let blockKey: String?
        /// Vùng chọn UTF-16 trên `shown`.
        let range: NSRange
        let minY: CGFloat
        let maxY: CGFloat

        var selectedText: String {
            let ns = shown as NSString
            guard range.location != NSNotFound, NSMaxRange(range) <= ns.length else { return "" }
            return ns.substring(with: range)
        }
    }

    private(set) var selection: Selection?
    @ObservationIgnored private weak var activeTextView: UITextView?

    /// Khối chữ báo vùng chọn mới (`nil` = khối đó hết bôi đen).
    func update(_ newSelection: Selection?, from textView: UITextView) {
        guard let newSelection else {
            // Khối cũ bị bỏ chọn sau khi khối khác đã nhận vùng chọn ⇒ bỏ qua.
            guard activeTextView == nil || activeTextView === textView else { return }
            activeTextView = nil
            if selection != nil { selection = nil }
            return
        }
        if let previous = activeTextView, previous !== textView {
            // Bỏ chọn khối cũ — delegate của nó có thể báo `nil` ngay trong lời gọi này, nên gán khối mới **sau**.
            previous.selectedRange = NSRange(location: 0, length: 0)
        }
        activeTextView = textView
        if selection != newSelection { selection = newSelection }
    }

    /// Bỏ bôi đen (chạm ra ngoài, bấm một ô của bong bóng).
    func clear() {
        let textView = activeTextView
        activeTextView = nil
        textView?.selectedRange = NSRange(location: 0, length: 0)
        if selection != nil { selection = nil }
    }
}
