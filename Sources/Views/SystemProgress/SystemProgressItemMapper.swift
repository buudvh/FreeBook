import Foundation

/// Chữ của từng việc đang chạy khi đưa ra màn khoá: cùng danh sách với mục "Đang chạy" của hub (`FloatingHubActivity`),
/// thêm luật ẩn tên. Ẩn khi truyện là NSFW hoặc app đang bật "Khoá cả app"; file từ trình duyệt và truyện nhập từ file
/// không biết nguồn nên ẩn khi công tắc NSFW đang bật.
@MainActor
struct SystemProgressItemMapper {
    struct Item {
        let id: String
        let title: String
        let subtitle: String
        let fraction: Double?
        /// Tên thật, chỉ dùng trong app (dòng ở màn Thông báo).
        let name: String
        /// `nil` = việc không có đường huỷ.
        let cancel: FloatingHubActivity.Cancel?
    }

    /// Đã ẩn tên thì ẩn tới khi việc xong: rời app là công tắc NSFW tự tắt, không giữ thì tên hiện ra đúng lúc đó.
    private var hiddenIds: Set<String> = []

    mutating func items() -> [Item] {
        let activities = FloatingHubActivity.items()
        hiddenIds.formIntersection(activities.map(\.id))
        return activities.map { activity in
            if shouldHideName(activity) { hiddenIds.insert(activity.id) }
            return item(activity, hidesName: hiddenIds.contains(activity.id))
        }
    }

    /// Việc vừa rời danh sách "Đang chạy" có thất bại không.
    static func didFail(id: String) -> Bool {
        if let uuid = parseUUID(id, prefix: "task-") {
            return DownloadManager.shared.tasks.first { $0.id == uuid }?.status == .failed
        }
        if let uuid = parseUUID(id, prefix: "browser-") {
            return BrowserDownloadSession.shared.failures.contains { $0.id == uuid }
        }
        if id == "backup" { return BackupCoordinator.shared.progress.phase == .failed }
        return ModelDownloadCenter.shared.entries.contains { "model-\($0.id)" == id && $0.state.isFailed }
    }

    private func shouldHideName(_ activity: FloatingHubActivity.Item) -> Bool {
        if AppLockSettings.locksApp { return true }
        if let task = Self.storyTask(activity) {
            return RepositoryFilterPolicy.isNsfwBook(bookId: task.bookId, packageId: task.extensionPackageId)
        }
        guard activity.id == "import" || activity.id.hasPrefix("browser-") else { return false }
        return RepositoryFilterPolicy.includesNsfwPreference
    }

    private func item(_ activity: FloatingHubActivity.Item, hidesName: Bool) -> Item {
        var title = activity.title
        var subtitle = activity.detail
        if activity.id == "backup" {
            // `detail` của sao lưu có thể mang tên truyện.
            let progress = BackupCoordinator.shared.progress
            subtitle = progress.phase.label
            if progress.totalUnits > 0 { subtitle += " (\(progress.completedUnits)/\(progress.totalUnits))" }
        } else if hidesName {
            if let task = Self.storyTask(activity) {
                title = task.displayTypeName
                subtitle = activity.detail.components(separatedBy: " · ").dropFirst().joined(separator: " · ")
            } else if activity.id == "import" {
                title = "Nhập truyện"
                subtitle = "Đang nhập…"
            } else if activity.id.hasPrefix("browser-") {
                title = "Tải file"
            }
        }
        return Item(
            id: activity.id,
            title: title,
            subtitle: subtitle.isEmpty ? "Đang chạy…" : subtitle,
            fraction: activity.fraction,
            name: activity.title,
            cancel: activity.cancel
        )
    }

    private static func storyTask(_ activity: FloatingHubActivity.Item) -> DownloadTask? {
        guard let uuid = parseUUID(activity.id, prefix: "task-") else { return nil }
        return DownloadManager.shared.tasks.first { $0.id == uuid }
    }

    private static func parseUUID(_ id: String, prefix: String) -> UUID? {
        guard id.hasPrefix(prefix) else { return nil }
        return UUID(uuidString: String(id.dropFirst(prefix.count)))
    }
}
