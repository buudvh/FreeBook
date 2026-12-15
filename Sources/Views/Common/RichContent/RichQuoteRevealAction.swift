import SwiftUI

/// Màn đọc gắn theo **hàng** (`ForumThreadContentView` / `NewsArticleContentView`): bấm "Thu gọn" một trích dẫn dài
/// (`RichQuoteBlockView`) ⇒ gọi trước khi gập. Hàng chứa trích dẫn đang là hàng đầu màn hình (đầu hàng đã trôi lên khỏi màn)
/// ⇒ màn cuộn đầu hàng về đầu vùng đọc, gập xong đầu trích dẫn vẫn trong tầm nhìn — không thì nội dung co lại phía trên màn,
/// người đọc mất chỗ.
///
/// Ngoài màn đọc (bình luận, chữ ký…) giá trị mặc định không làm gì.
struct RichQuoteRevealAction {
    let handler: () -> Void

    init(_ handler: @escaping () -> Void) {
        self.handler = handler
    }

    func callAsFunction() {
        handler()
    }

    /// Khoá environment lồng trong type (một type chính mỗi file); `defaultValue` tính toán, không lưu closure tĩnh.
    struct Key: EnvironmentKey {
        static var defaultValue: RichQuoteRevealAction {
            RichQuoteRevealAction {}
        }
    }
}

extension EnvironmentValues {
    var richQuoteReveal: RichQuoteRevealAction {
        get { self[RichQuoteRevealAction.Key.self] }
        set { self[RichQuoteRevealAction.Key.self] = newValue }
    }
}
