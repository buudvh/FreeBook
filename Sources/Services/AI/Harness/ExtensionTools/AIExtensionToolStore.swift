import Foundation

/// Lựa chọn của người dùng cho từng tiện ích công cụ (bật / tắt tiện ích, từng công cụ, từng quyền). Khoá theo `packageId`,
/// xoá khi gỡ tiện ích (`ExtensionTransactionCoordinator`).
final class AIExtensionToolStore: @unchecked Sendable {
    static let shared = AIExtensionToolStore()
    static let didChangeNotification = Notification.Name("aiExtensionToolStoreDidChange")

    private static let key = "FreeBook_AIExtensionTools_V1"
    private let lock = NSLock()
    private var table: [String: AIExtensionToolPreferences]

    private init() {
        table = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode([String: AIExtensionToolPreferences].self, from: $0) } ?? [:]
    }

    func preferences(packageId: String) -> AIExtensionToolPreferences {
        lock.lock()
        defer { lock.unlock() }
        return table[packageId] ?? AIExtensionToolPreferences()
    }

    func update(packageId: String, _ change: (inout AIExtensionToolPreferences) -> Void) {
        write { table in
            var value = table[packageId] ?? AIExtensionToolPreferences()
            change(&value)
            table[packageId] = value
        }
    }

    func remove(packageIds: Set<String>) {
        write { table in
            for id in packageIds { table[id] = nil }
        }
    }

    private func write(_ change: (inout [String: AIExtensionToolPreferences]) -> Void) {
        lock.lock()
        let old = table
        change(&table)
        let new = table
        if new != old, let data = try? JSONEncoder().encode(new) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
        lock.unlock()
        guard new != old else { return }
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
    }
}
