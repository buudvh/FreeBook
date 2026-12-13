import Foundation
import Observation

/// Bộ đếm **hàng đang hiện** của một danh sách mục lục — để viên "về chương đang đọc" (`ChapterTOCCurrentChapterPill`) chỉ
/// hiện khi hàng của chương đó đã cuộn khuất (1.3.1267, anh Bửu: "nút về chương ở hai mục lục phải ẩn nếu chương đó còn thấy
/// được").
///
/// - Hàng gọi `appeared` / `disappeared` theo `onAppear` / `onDisappear` của nó (ô của `List` hiện ra / khuất đi), khoá =
///   **id hàng** của danh sách: chỉ số chương ở sheet nghe (id `ForEach` = `\.index`), **vị trí hiển thị** ở mục lục Reader
///   (id `ForEach` = vị trí; ↓↑ không dựng lại hàng nên bên gọi tự kiểm lại khi đổi thứ tự).
/// - Đếm theo số lần, không dùng tập: dựng lại danh sách (đổi thứ tự, bật / tắt tìm) có thể báo "hiện" của hàng mới **trước**
///   "khuất" của hàng cũ cùng chỉ số — tập sẽ xoá nhầm, số đếm thì còn 1.
/// - Bộ đếm `@ObservationIgnored`: mỗi hàng hiện ra chỉ ghi vào đây, không view nào vẽ lại theo từng bước cuộn. Bên gọi giữ
///   bộ đếm bằng `@State`, chỉ gọi `scheduleCheck` khi hàng của **chính** chương cần xét hiện / khuất (hoặc chương đó đổi).
/// - Thuộc tính được theo dõi **duy nhất** là `isTargetRowVisible`, và chỉ `ChapterTOCCurrentChapterPillSlot` đọc nó trong
///   `body` ⇒ viên hiện / ẩn chỉ vẽ lại chỗ đặt viên, không dựng lại view chứa `List` (1.3.1285 — trước đó kết quả đẩy vào
///   một `@State Bool` của view chứa danh sách, đổi trong `withAnimation` ⇒ cả mục lục dựng lại giữa lúc cuộn, giật).
/// - `scheduleCheck` gộp các báo trong một nhịp ngắn: lúc dựng lại danh sách hàng cũ có thể khuất trước khi hàng mới hiện
///   ⇒ không để viên nháy hiện rồi ẩn.
@Observable
final class ChapterTOCVisibleRows {
    /// Hàng của chương cần xét đang hiện — kết quả lượt `scheduleCheck` gần nhất. Mở mục lục là danh sách tự cuộn tới chương
    /// đó ⇒ mặc định coi như đang hiện (viên ẩn).
    private(set) var isTargetRowVisible = true

    @ObservationIgnored private var counts: [Int: Int] = [:]
    @ObservationIgnored private var pendingCheck: DispatchWorkItem?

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

    /// Sau `delay` giây ghi `contains(index)` vào `isTargetRowVisible`; gọi lại trước hạn thì huỷ lượt trước. Chạy trên main.
    func scheduleCheck(index: Int, delay: TimeInterval = 0.15) {
        pendingCheck?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingCheck = nil
            let visible = self.contains(index)
            // `@Observable` báo đổi cả khi gán cùng giá trị ⇒ chỉ gán khi khác.
            guard visible != self.isTargetRowVisible else { return }
            self.isTargetRowVisible = visible
        }
        pendingCheck = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }
}
