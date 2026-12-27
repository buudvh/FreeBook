import Foundation

/// Cài đặt "Khoá app" (Cài đặt › Chung › Khoá app). Cả hai kiểu khoá mặc định tắt.
enum AppLockSettings {
    static let locksAppKey = "appLockLocksApp"
    static let locksNsfwKey = "appLockLocksNsfw"
    static let keepsNsfwKey = "appLockKeepsNsfwOnLeave"
    static let relockDelayKey = "appLockRelockDelay"
    static let coversSwitcherKey = "appLockCoversSwitcher"

    static let defaultRelockDelay = 60
    /// Giây rời app trước khi khoá lại; 0 = ngay lập tức.
    static let relockDelays = [0, 60, 300, 900]

    /// Hỏi Face ID mỗi khi mở app.
    static var locksApp: Bool {
        UserDefaults.standard.bool(forKey: locksAppKey)
    }

    /// Hỏi Face ID khi bật công tắc NSFW.
    static var locksNsfw: Bool {
        UserDefaults.standard.bool(forKey: locksNsfwKey)
    }

    /// Đang bật NSFW và có "Giữ NSFW khi rời app": rời app thì khoá chứ không tắt NSFW. Mọi chỗ tắt NSFW lúc rời app /
    /// mở lại app phải hỏi cờ này.
    static var keepsNsfwOnLeave: Bool {
        locksNsfw
            && UserDefaults.standard.bool(forKey: keepsNsfwKey)
            && RepositoryFilterPolicy.includesNsfwPreference
    }

    static var relockDelay: TimeInterval {
        let stored = UserDefaults.standard.object(forKey: relockDelayKey) as? Int
        return TimeInterval(max(0, stored ?? defaultRelockDelay))
    }

    /// Che màn ở trình chuyển app. Chưa chọn lần nào ⇒ theo "Khoá cả app".
    static var coversSwitcher: Bool {
        UserDefaults.standard.object(forKey: coversSwitcherKey) as? Bool ?? locksApp
    }

    static func title(ofDelay seconds: Int) -> String {
        seconds == 0 ? "Ngay lập tức" : "\(seconds / 60) phút"
    }
}
