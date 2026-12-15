import SwiftUI

/// Khung **cỡ cố định** của ảnh / video trong bài diễn đàn / bài báo (đợt tái cấu trúc ảnh / video — anh Bửu: "diễn đàn mở
/// video, ảnh dễ vỡ giao diện", triệu chứng khung nhảy và ảnh / video tràn, chồng lên chữ).
///
/// Cỡ khung chỉ do **tỉ lệ** + bề ngang cột quyết định: lớp nền `Color.clear` lấy tỉ lệ, nội dung (ảnh, ô chờ, khung phát,
/// điều khiển) nằm trong `overlay` nên không đổi được cỡ khung — ảnh về, bấm ▶, điều khiển hiện / ẩn đều không làm hàng
/// đổi cao; phần vẽ tràn bị cắt theo khung (không chồng lên chữ). Bề ngang luôn ≤ cột (`maxWidth` chỉ thu hẹp thêm).
struct RichMediaFrame<Content: View>: View {
    /// Rộng / cao; ≤ 0 ⇒ 16:9.
    let aspectRatio: CGFloat
    /// Bề ngang tối đa (pt) — ảnh không phóng quá cỡ thật; `nil` = đủ cột.
    var maxWidth: CGFloat? = nil
    var alignment: Alignment = .center
    var cornerRadius: CGFloat = 8
    @ViewBuilder let content: () -> Content

    var body: some View {
        Color.clear
            .aspectRatio(aspectRatio > 0 ? aspectRatio : 16.0 / 9.0, contentMode: .fit)
            .frame(maxWidth: maxWidth)
            .overlay { content() }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .contentShape(Rectangle())
            .frame(maxWidth: .infinity, alignment: alignment)
    }
}
