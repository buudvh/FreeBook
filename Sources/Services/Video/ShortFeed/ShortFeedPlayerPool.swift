import Foundation

/// Giữ các `ShortFeedPlayerSlot` của feed: tối đa 3 (trang đang xem, trang kế, trang trước — vuốt ngược không chờ nạp lại).
///
/// Cảnh báo bộ nhớ hoặc lỗi hết bộ giải mã (-11839: mỗi `AVPlayerItem` giữ một bộ giải mã phần cứng; cộng phim thường ở
/// cửa sổ nhỏ có thể vượt trần) ⇒ hạ còn 2 cho tới hết phiên feed. Slot bị bỏ luôn được `tearDown()`.
@MainActor
final class ShortFeedPlayerPool {
    static let normalCapacity = 3
    static let reducedCapacity = 2

    private(set) var capacity = ShortFeedPlayerPool.normalCapacity
    private var slots: [String: ShortFeedPlayerSlot] = [:]

    var isEmpty: Bool { slots.isEmpty }

    func slot(for id: String) -> ShortFeedPlayerSlot? {
        slots[id]
    }

    /// Slot cho `id` (đã có thì trả luôn). `priority` = id theo thứ tự cần giữ (đang xem trước); đầy thì bỏ slot nằm ngoài
    /// `capacity` mục đầu của `priority`. Không còn chỗ cho `id` ⇒ `nil`. Kế hoạch nhúng trang ⇒ `nil`.
    func makeSlot(
        for id: String,
        source: ShortFeedResolvedSource,
        muted: Bool,
        priority: [String],
        onEvent: @escaping (ShortFeedPlayerSlot, ShortFeedPlayerSlot.Event) -> Void
    ) -> ShortFeedPlayerSlot? {
        if let existing = slots[id] { return existing }
        let allowed = Array(priority.prefix(capacity))
        guard allowed.contains(id) else { return nil }
        retain(only: Set(allowed))
        guard slots.count < capacity, let slot = ShortFeedPlayerSlot(entryId: id, source: source, muted: muted) else { return nil }
        slot.onEvent = onEvent
        slots[id] = slot
        return slot
    }

    /// Bỏ mọi slot ngoài `ids`.
    func retain(only ids: Set<String>) {
        for (id, slot) in slots where !ids.contains(id) {
            slot.tearDown()
            slots.removeValue(forKey: id)
        }
    }

    func remove(_ id: String) {
        slots.removeValue(forKey: id)?.tearDown()
    }

    /// Hạ trần còn 2 (một lần mỗi phiên) rồi bỏ slot thừa theo `priority`.
    func reduceCapacity(reason: String, priority: [String]) {
        guard capacity > Self.reducedCapacity else { return }
        capacity = Self.reducedCapacity
        AppLogger.shared.log("⚠️ [ShortFeed] \(reason) ⇒ chỉ giữ \(capacity) trình phát")
        retain(only: Set(priority.prefix(capacity)))
    }

    func setMuted(_ muted: Bool) {
        for slot in slots.values { slot.setMuted(muted) }
    }

    /// Dừng mọi slot trừ `id` (`nil` ⇒ dừng hết).
    func pauseAll(except id: String? = nil) {
        for (slotId, slot) in slots where slotId != id {
            slot.pause()
        }
    }

    func tearDownAll() {
        for slot in slots.values { slot.tearDown() }
        slots = [:]
    }
}
