import Foundation

/// Công tắc "Tự bỏ qua mở đầu / kết thúc" của ngăn kéo `⋯` trình phát, nhớ **theo tiện ích** (khuôn
/// `VideoQualityPreferenceStore` / `VideoHardSubtitlePreferenceStore`): nguồn nào khai `timeSkip` thì thường cả nguồn đều
/// khai. Không nhớ theo phim để khỏi phải chép / xoá theo `bookId` khi Đổi nguồn. Thiếu khoá = **tắt**.
///
/// Chỉ ngăn kéo (`VideoAutoSkipDrawerRow`) ghi; phiên (`VideoPlaybackSession+AutoSkip`) chỉ đọc lúc đầu phát vừa vào một
/// đoạn `timeSkip` ⇒ đổi công tắc là có tác dụng ngay, không cần làm mới gì.
enum VideoAutoSkipPreferenceStore {
    /// `[packageId: Bool]` trong `UserDefaults`.
    static let defaultsKey = "videoAutoSkipSegmentsByPackage"

    static func isEnabled(packageId: String?) -> Bool {
        let map = UserDefaults.standard.dictionary(forKey: defaultsKey) as? [String: Bool] ?? [:]
        return map[key(for: packageId)] ?? false
    }

    static func setEnabled(_ enabled: Bool, packageId: String?) {
        var map = UserDefaults.standard.dictionary(forKey: defaultsKey) as? [String: Bool] ?? [:]
        map[key(for: packageId)] = enabled ? true : nil
        UserDefaults.standard.set(map, forKey: defaultsKey)
    }

    /// Phim nhập từ file / không rõ tiện ích dùng chung khoá `"local"` (như `VideoHardSubtitlePreferenceStore`).
    private static func key(for packageId: String?) -> String {
        let trimmed = packageId?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "local" : trimmed
    }
}
