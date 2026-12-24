import Foundation
import Observation

/// Chip một nút của trình phát phim / màn nghe (`MediaSeekChip`), khuôn `playbackNotice`: hiện ngay, tự ẩn sau 5 giây,
/// chip mới thay chip cũ. Mỗi phiên giữ một bản (`VideoPlaybackSession.seekChip`, `AudioPlaybackSession.seekChip`) và là
/// bên duy nhất gọi `show` / `clear` / `armResume`; View chỉ đọc `chip` rồi gọi hành động của phiên (phiên lấy chip ra bằng
/// `take`, chip đã đổi thì thôi).
///
/// Khác `playbackNotice` / `AudioPlaybackNotice` (chữ trơn, không nhận chạm; dòng báo nhạc còn thành toast ngoài màn
/// nghe): chip có nút nên vẽ ở chỗ riêng, chỉ trên màn xem / màn nghe.
///
/// Chip "Tiếp tục từ …" chỉ cho lượt **mở**: phiên ghi `loadGeneration` của lượt nạp đầu tiên lúc mở (`armResume`), item
/// tua tới giây đã lưu thì báo kèm generation của nó (`resumeDidApply`). Nạp lại cùng tập / bài (đổi server, thử lại, bản
/// tải ↔ trực tuyến, dự phòng mất tiếng) cũng tua tới giây đang xem nhưng mang generation mới ⇒ không hiện chip.
@MainActor
@Observable
final class MediaSeekChipState {
    static let displayNanoseconds: UInt64 = 5_000_000_000

    private(set) var chip: MediaSeekChip?

    @ObservationIgnored private var lastId = 0
    @ObservationIgnored private var hideTask: Task<Void, Never>?
    /// `loadGeneration` của lượt nạp mở phim / album đang chờ tua tới giây đã lưu.
    @ObservationIgnored private var resumeLoadGeneration: Int?

    /// Gọi **ngay sau** lượt nạp đầu tiên của lần mở (lượt nạp mới gọi `clear()` trước, nên phải gọi sau).
    func armResume(loadGeneration: Int) {
        resumeLoadGeneration = loadGeneration
    }

    /// Item của lượt nạp `loadGeneration` vừa tua tới `seconds` đã lưu ⇒ đúng lượt mở thì hiện "Tiếp tục từ … · Xem từ đầu".
    /// `startSeconds` = chỗ "Xem từ đầu" tua về (phim nhúng có thể mở ở giữa một video dài).
    func resumeDidApply(seconds: Int, loadGeneration: Int, startSeconds: Double = 0) {
        guard resumeLoadGeneration == loadGeneration else { return }
        resumeLoadGeneration = nil
        show(.resumed(seconds: seconds), targetSeconds: startSeconds)
    }

    /// Hiện chip mới (thay chip đang hiện, nếu có) rồi tự ẩn sau `displayNanoseconds`.
    func show(_ kind: MediaSeekChip.Kind, targetSeconds: Double) {
        lastId += 1
        let id = lastId
        chip = MediaSeekChip(id: id, kind: kind, targetSeconds: max(0, targetSeconds))
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: Self.displayNanoseconds)
            guard !Task.isCancelled, let self, self.chip?.id == id else { return }
            self.chip = nil
        }
    }

    /// Bấm nút của chip `id`: ẩn chip và trả nó; `nil` khi chip đó đã ẩn hoặc đã bị chip khác thay.
    func take(_ id: Int) -> MediaSeekChip? {
        guard let current = chip, current.id == id else { return nil }
        clear()
        return current
    }

    /// Lượt nạp mới / dừng hẳn: chip của item cũ không còn đúng, lượt mở đang chờ (nếu có) cũng thôi.
    func clear() {
        hideTask?.cancel()
        hideTask = nil
        resumeLoadGeneration = nil
        if chip != nil { chip = nil }
    }
}
