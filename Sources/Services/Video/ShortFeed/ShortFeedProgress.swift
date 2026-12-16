import Foundation
import Observation

/// Giây đang phát / độ dài của trang đang xem, cập nhật theo nhịp 0,5 s của player. Tách khỏi `ShortFeedModel` để mỗi nhịp
/// chỉ thanh tiến độ vẽ lại — cả trang (lớp phủ, nút, chữ) không dựng lại theo đồng hồ.
@MainActor
@Observable
final class ShortFeedProgress {
    private(set) var seconds: Double = 0
    private(set) var duration: Double = 0

    /// 0…1; chưa biết độ dài (đang nạp, phát trực tiếp) ⇒ 0.
    var fraction: Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, seconds / duration))
    }

    func update(seconds: Double, duration: Double) {
        let clampedSeconds = max(0, seconds)
        let clampedDuration = max(0, duration)
        // Nhịp đứng yên (đang dừng) không ghi lại ⇒ không vẽ lại thanh.
        guard abs(clampedSeconds - self.seconds) >= 0.05 || clampedDuration != self.duration else { return }
        self.seconds = clampedSeconds
        self.duration = clampedDuration
    }

    func reset() {
        if seconds != 0 { seconds = 0 }
        if duration != 0 { duration = 0 }
    }
}
