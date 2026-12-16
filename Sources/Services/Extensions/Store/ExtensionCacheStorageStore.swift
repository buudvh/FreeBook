import Foundation
import os

/// `cacheStorage` của tiện ích JavaScript (hợp đồng: "may be cleared by system"): kho **trong RAM**, dùng chung mọi
/// `JSExecutor` của app, khoá theo cùng namespace với `localStorage` (`packageId`; bản nháp ngoài `extensions/` ⇒
/// "path:" + md5; không có path ⇒ "global"). Trước đây là object JS trong context ⇒ chỉ sống trong một executor:
/// detail ghi thì toc / chap (executor khác) đọc ra `null`.
///
/// - **Không ghi đĩa**, mất khi tắt app (ghi đĩa thì phải khai thêm danh mục Dung lượng / Dọn rác).
/// - Mỗi namespace tối đa `capacityBytes` (byte UTF-8 của khoá + giá trị); vượt ⇒ bỏ mục ghi cũ nhất trước. Một mục
///   lớn hơn cả trần ⇒ không lưu (giá trị cũ cùng khoá cũng bỏ, kẻo đọc ra bản cũ).
/// - API đồng bộ, gọi thẳng từ thread JavaScriptCore (`@convention(block)`, executor chạy nhiều luồng): chỉ giữ
///   lock lúc đọc / ghi dictionary.
final class ExtensionCacheStorageStore: @unchecked Sendable {
    static let shared = ExtensionCacheStorageStore()

    /// Trần mỗi tiện ích: 5 MB.
    static let capacityBytes = 5 * 1024 * 1024

    private struct Entry: Sendable {
        var value: String
        var bytes: Int
        /// Số thứ tự lần ghi; mục trong `writeOrder` mang số khác ⇒ đã bị ghi đè / xoá, bỏ qua khi dọn.
        var sequence: Int
    }

    private struct OrderMark: Sendable {
        var key: String
        var sequence: Int
    }

    private struct Space: Sendable {
        var entries: [String: Entry] = [:]
        /// Khoá theo thứ tự ghi (cũ trước), dọn lười: `orderStart` là mốc đã dọn tới; gọn mảng khi mốc chết nhiều.
        var writeOrder: [OrderMark] = []
        var orderStart = 0
        var bytes = 0
    }

    private struct State: Sendable {
        var spaces: [String: Space] = [:]
        var nextSequence = 0
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    private init() {}

    func value(namespace: String, key: String) -> String? {
        state.withLock { $0.spaces[namespace]?.entries[key]?.value }
    }

    func setValue(_ value: String, namespace: String, key: String) {
        let bytes = key.utf8.count + value.utf8.count
        state.withLock { s in
            // Lấy hẳn ra khỏi dictionary (không chép) ⇒ sửa tại chỗ, không copy-on-write cả kho mỗi lần ghi.
            var space = s.spaces.removeValue(forKey: namespace) ?? Space()
            if let old = space.entries.removeValue(forKey: key) {
                space.bytes -= old.bytes
            }
            if bytes <= Self.capacityBytes {
                s.nextSequence &+= 1
                space.entries[key] = Entry(value: value, bytes: bytes, sequence: s.nextSequence)
                space.writeOrder.append(OrderMark(key: key, sequence: s.nextSequence))
                space.bytes += bytes
                Self.evictOldest(in: &space)
            }
            s.spaces[namespace] = space.entries.isEmpty ? nil : space
        }
    }

    func removeValue(namespace: String, key: String) {
        state.withLock { s in
            guard s.spaces[namespace]?.entries[key] != nil, var space = s.spaces.removeValue(forKey: namespace) else { return }
            if let old = space.entries.removeValue(forKey: key) {
                space.bytes -= old.bytes
            }
            s.spaces[namespace] = space.entries.isEmpty ? nil : space
        }
    }

    func removeAll(namespace: String) {
        state.withLock { s in
            s.spaces[namespace] = nil
        }
    }

    /// Bỏ mục ghi cũ nhất tới khi về dưới trần, rồi gọn `writeOrder` khi phần đã dọn chiếm quá nửa mảng hoặc mốc
    /// chết (khoá ghi đè nhiều lần) vượt xa số mục ⇒ mảng không phình quá ~2 lần số mục.
    private static func evictOldest(in space: inout Space) {
        while space.bytes > capacityBytes, space.orderStart < space.writeOrder.count {
            let mark = space.writeOrder[space.orderStart]
            space.orderStart += 1
            guard let entry = space.entries[mark.key], entry.sequence == mark.sequence else { continue }
            space.entries[mark.key] = nil
            space.bytes -= entry.bytes
        }
        let pending = space.writeOrder.count - space.orderStart
        let mostlyConsumed = space.orderStart > 0 && space.orderStart * 2 >= space.writeOrder.count
        guard mostlyConsumed || pending > space.entries.count * 2 + 64 else { return }
        let entries = space.entries
        space.writeOrder = space.writeOrder[space.orderStart...].filter { entries[$0.key]?.sequence == $0.sequence }
        space.orderStart = 0
    }
}
