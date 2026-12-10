import Foundation

/// Luật lọc đang bật của "Name từ tiện ích" — **chung mọi truyện, mọi tiện ích** (plan 2026-12-10, N5 "nhớ chung").
///
/// Lưu `UserDefaults` khoá `nameSourceFilterRules` = mảng `rawValue` các luật **đang bật** (chữ đầu thường, không dấu chấm
/// ⇒ Backup tự gói). Chưa có khoá ⇒ mặc định (`NameSourceFilterRule.isEnabledByDefault`). Luật khoá (`isLocked`) luôn bật
/// dù giá trị lưu nói gì. Đọc `UserDefaults` mỗi lần (khôi phục Backup có hiệu lực ngay), không phát thay đổi — màn đọc
/// lại sau khi ghi.
enum NameSourceFilterSettingsStore {
    static let defaultsKey = "nameSourceFilterRules"

    static func enabledRules(defaults: UserDefaults = .standard) -> Set<NameSourceFilterRule> {
        var rules: Set<NameSourceFilterRule>
        if let stored = defaults.array(forKey: defaultsKey) as? [String] {
            rules = Set(stored.compactMap { NameSourceFilterRule(rawValue: $0) })
        } else {
            rules = Set(NameSourceFilterRule.allCases.filter(\.isEnabledByDefault))
        }
        rules.formUnion(NameSourceFilterRule.allCases.filter(\.isLocked))
        return rules
    }

    static func setEnabled(_ enabled: Bool, rule: NameSourceFilterRule, defaults: UserDefaults = .standard) {
        guard !rule.isLocked else { return }
        var rules = enabledRules(defaults: defaults)
        if enabled {
            rules.insert(rule)
        } else {
            rules.remove(rule)
        }
        let ordered = NameSourceFilterRule.allCases.filter { rules.contains($0) }.map(\.rawValue)
        defaults.set(ordered, forKey: defaultsKey)
        AppLogger.shared.log("🧩 [NameSource] Luật lọc \(rule.rawValue) ⇒ \(enabled ? "bật" : "tắt")")
    }
}
