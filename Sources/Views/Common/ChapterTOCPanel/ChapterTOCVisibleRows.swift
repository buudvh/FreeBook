import Foundation

/// Bộ đếm **hàng đang hiện** của một danh sách mục lục — để viên "về chương đang đọc" (`ChapterTOCCurrentChapterPill`) chỉ
/// hiện khi hàng của chương đó đã cuộn khuất (1.3.1267, anh Bửu: "nút về chương ở hai mục lục phải ẩn nếu chương đó còn thấy
/// được").
///
/// - Hàng gọi `appeared` / `disappeared` theo `onAppear` / `onDisappear` của nó (ô của `List` hiện ra / khuất đi), khoá =
///   chỉ số **logic** của chương.
/// - Đếm theo số lần, không dùng tập: dựng lại danh sách (đổi thứ tự, bật / tắt tìm) có thể báo "hiện" của hàng mới **trước**
///   "khuất" của hàng cũ cùng chỉ số — tập sẽ xoá nhầm, số đếm thì còn 1.
/// - Lớp thường, **không** `@Observable`: mỗi hàng hiện ra chỉ ghi vào đây, danh sách không vẽ lại theo từng bước cuộn. Bên
///   gọi giữ nó bằng `@State`, chỉ gọi `scheduleCheck` khi hàng của **chính** chương cần xét hiện / khuất (hoặc chương đó
///   đổi) rồi đẩy kết quả vào một `@State Bool`.
/// - `scheduleCheck` gộp các báo trong một nhịp ngắn: lúc dựng lại danh sách hàng cũ có thể khuất trước khi hàng mới hiện
///   ⇒ không để viên nháy hiện rồi ẩn.
final class ChapterTOCVisibleRows {
    private var counts: [Int: Int] = [:]
    private var pendingCheck: DispatchWorkItem?

    func appeared(_ index: Int) {
        counts[index, default: 0] += 1
    }

    func disappeared(_ index: Int) {
        guard let count = counts[index] else { return }
        if count <= 1 {
            counts.removeValue(forKey: index)
        } else {
            counts[index] = count - 1
        }
    }

    /// Hàng của chương `index` đang nằm trong vùng hiện của danh sách (kể cả mới lộ một phần).
    func contains(_ index: Int) -> Bool {
        counts[index] != nil
    }

    /// Sau `delay` giây báo `apply(contains(index))`; gọi lại trước hạn thì huỷ lượt trước. Chạy trên main.
    func scheduleCheck(index: Int, delay: TimeInterval = 0.15, apply: @escaping (Bool) -> Void) {
        pendingCheck?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingCheck = nil
            apply(self.contains(index))
        }
        pendingCheck = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }
}
