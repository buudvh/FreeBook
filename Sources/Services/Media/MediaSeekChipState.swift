import Foundation
import Observation

/// Chip một nút của trình phát phim (`MediaSeekChip`), khuôn `playbackNotice`: hiện ngay, tự ẩn sau 5 giây, chip mới
/// thay chip cũ. Phiên giữ một bản (`VideoPlaybackSession.seekChip`) và là bên duy nhất gọi `show` / `clear`; View chỉ đọc
/// `chip` rồi gọi hành động của phiên (phiên lấy chip ra bằng `take`, chip đã đổi thì thôi).
///
/// Khác `playbackNotice` (chữ trơn, không nhận chạm): chip có nút nên vẽ ở chỗ riêng, không chung dải báo.
@MainActor
@Observable
final class MediaSeekChipState {
    static let displayNanoseconds: UInt64 = 5_000_000_000

    private(set) var chip: MediaSeekChip?

    @ObservationIgnored private var lastId = 0
    @ObservationIgnored private var hideTask: Task<Void, Never>?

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

    /// Lượt nạp mới / dừng hẳn: chip của item cũ không còn đúng.
    func clear() {
        hideTask?.cancel()
        hideTask = nil
        if chip != nil { chip = nil }
    }
}
