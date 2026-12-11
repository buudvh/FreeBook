import SwiftUI

/// Chỗ đặt viên "về chương đang đọc" (`ChapterTOCCurrentChapterPill`) của một danh sách mục lục: viên có mặt khi `isEnabled`
/// và hàng chương cần xét đã cuộn khuất (`ChapterTOCVisibleRows.isTargetRowVisible == false`).
///
/// - Cờ hiện / khuất chỉ đọc trong `body` **của view này** ⇒ viên hiện / ẩn chỉ vẽ lại chỗ đặt viên, view chứa `List` không
///   dựng lại (1.3.1285, anh Bửu: mục lục giật mỗi lần viên hiện / ẩn).
/// - Hiện / ẩn **tức thì**, không hiệu ứng (anh Bửu: "bỏ hiệu ứng đi, để ẩn hiện đơn giản thôi" — 1.3.1267–1284 phóng / thu
///   bằng lò xo). `.transition(.identity)` giữ luật này cả khi lượt đổi lỡ rơi vào một transaction có animation.
/// - `pill` chỉ gọi khi viên có mặt ⇒ tên chương trên viên không phải tính lúc viên ẩn.
/// - Bên gọi đặt chỗ này trong `overlay(alignment: .bottomTrailing)` (hoặc `ZStack` canh dưới phải) của danh sách.
struct ChapterTOCCurrentChapterPillSlot<Pill: View>: View {
    let rows: ChapterTOCVisibleRows
    var isEnabled = true
    @ViewBuilder let pill: () -> Pill

    var body: some View {
        if isEnabled, !rows.isTargetRowVisible {
            pill()
                .transition(.identity)
        }
    }
}
