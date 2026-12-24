import SwiftUI

/// Nhãn `tag` của item ở **cột chữ** của hàng danh sách: chữ màu đứng đầu dòng phụ ("Hoàn Thành · mô tả…"), thay cho
/// `CoverTagBadge` trên bìa — bìa của hàng chỉ rộng 32–80pt nên chữ trên bìa bị cắt. Nối thẳng vào `Text` của dòng phụ nên
/// hàng không cao thêm. Bìa lớn (lưới, thẻ, banner) vẫn dùng `CoverTagBadge`. Chuỗi phải được dịch sẵn.
enum ItemTagText {
    private static let color = Color(red: 0.95, green: 0.75, blue: 0.47)

    /// `true` khi `tag` có chữ — dòng phụ rỗng vẫn phải vẽ để hiện nhãn.
    static func hasTag(_ tag: String) -> Bool {
        !tag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// `tag · text`; thiếu một vế thì chỉ còn vế kia. Font, màu của `text` và `lineLimit` do nơi gọi đặt.
    static func prefixed(tag: String, text: String) -> Text {
        let tag = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tag.isEmpty else { return Text(text) }
        let label = Text(tag).fontWeight(.semibold).foregroundColor(color)
        return text.isEmpty ? label : label + Text(verbatim: " · " + text)
    }
}
