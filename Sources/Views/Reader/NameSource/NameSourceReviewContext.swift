import SwiftUI

/// Phần riêng của "Name từ tiện ích" mà màn duyệt name dùng chung (`ReaderAINameReviewSheet.nameSource(_:)`, mockup N4):
/// tiêu đề "<nguồn> · <bộ>", nút ⚙ mở sheet "Luật lọc" (trình bày ở gốc màn "Name từ tiện ích" để phủ lên màn duyệt), và
/// lấy lại danh sách sau khi luật đổi (`rulesRevision` tăng ⇒ `Sync` gán `names` = bản đã áp lại của phiên).
struct NameSourceReviewContext {
    let title: String
    let rulesRevision: Int
    let openRules: () -> Void
    let currentNames: () -> [AIExtractedName]

    /// Gắn ở `body` của màn duyệt: luật đổi ⇒ thay danh sách đang duyệt bằng bản phiên vừa áp lại.
    struct Sync: ViewModifier {
        let context: NameSourceReviewContext?
        @Binding var names: [AIExtractedName]

        func body(content: Content) -> some View {
            content.onChange(of: context?.rulesRevision) { _, _ in
                guard let context else { return }
                names = context.currentNames()
            }
        }
    }
}
