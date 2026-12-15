import Foundation

/// Nguồn duy nhất cho lịch tự động dùng chung của Google Drive và Telegram.
///
/// Cùng khuôn với [`NewChapterCheckPolicy`](../NewChapters/NewChapterCheckPolicy.swift): hai chế độ
/// `.cooldown` / `.daily`, mốc lần chạy cuối nằm trong UserDefaults, và mọi hằng chặn tải khai ở đây
/// chứ không nhân bản sang coordinator hay view.
///
/// Cờ Drive mặc định **tắt** (1.3.1259, anh Bửu: "Google Drive mặc định tắt nhé" — chọn áp cả máy chưa từng gạt công tắc;
/// trước đó mặc định bật nên máy chưa đăng nhập Drive bị nhắc mỗi 24 giờ). Lượt chỉ gửi tới đích đã sẵn sàng; Telegram mặc
/// định tắt và cần cấu hình Bot trước khi bật.
enum DriveAutoBackupPolicy {
    enum Mode: String, CaseIterable, Sendable {
        case cooldown
        case daily

        var displayName: String {
            switch self {
            case .cooldown: return "Theo chu kỳ"
            case .daily: return "Mỗi ngày một lần"
            }
        }
    }

    static let enabledKey = "driveAutoBackupEnabled"
    static let modeKey = "driveAutoBackupMode"
    static let cooldownHoursKey = "driveAutoBackupCooldownHours"
    static let dailyHourKey = "driveAutoBackupDailyHour"
    static let scopesKey = "driveAutoBackupScopes"
    static let telegramEnabledKey = "telegramAutoBackupEnabled"
    private static let lastRunKey = "driveAutoBackupLastRunAt"
    private static let lastLinkWarningKey = "driveAutoBackupLastLinkWarningAt"
    private static let lastTelegramWarningKey = "driveAutoBackupLastTelegramWarningAt"

    /// Khoảng cách tối thiểu giữa hai lời nhắc "đang bật tự động mà chưa đăng nhập Drive" (cả "chưa cấu hình Telegram").
    private static let linkWarningCooldown: TimeInterval = 24 * 3600

    /// Số bản `freebook-auto-*.fbbackup` được giữ lại trên Drive. Bản thứ 6 trở đi (cũ nhất trước)
    /// bị xoá ngay sau khi bản mới tải lên xong.
    static let maxVersions = 5

    /// Số bản `freebook-auto-*.fbbackup` được giữ lại **trong máy** (anh Bửu: "chỉ giữ 1 bản ở máy thôi").
    /// Không hạ về 0: cổng "không có gì đổi" (`isUnchanged`) cần archive của lượt thành công gần nhất còn
    /// trong `backups/`, và bản này là thứ để gửi tay lại khi một đích lỗi.
    static let maxLocalVersions = 1

    /// Hoãn trước khi chạy lượt đầu sau khi mở app: nén archive + upload là việc nặng, để nó đấu
    /// với lúc khởi động (nạp từ điển, kiểm tra chương mới) là làm app giật ngay khi vừa mở.
    static let startupDelayNanoseconds: UInt64 = 25_000_000_000

    /// Nhóm nội dung mặc định cho lượt **tự động**: đủ để dựng lại thư viện mà archive vẫn nhỏ.
    /// Cố ý bỏ `.content` (chương tải offline) và `.dictShared` (từ điển chung vài trăm MB) — hai
    /// nhóm này tải lại được, mà lượt tự động thì chạy hằng ngày trên mạng của người dùng.
    static let defaultScopes: Set<BackupScope> = [.books, .extensions, .dictBooks, .dictCustom]

    static var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? false }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    static var isTelegramEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: telegramEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: telegramEnabledKey) }
    }

    static var hasEnabledDestination: Bool { isEnabled || isTelegramEnabled }

    static var mode: Mode {
        get {
            guard let raw = UserDefaults.standard.string(forKey: modeKey), let mode = Mode(rawValue: raw) else {
                return .cooldown
            }
            return mode
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: modeKey) }
    }

    static var cooldownHours: Int {
        get {
            let stored = UserDefaults.standard.object(forKey: cooldownHoursKey) as? Int ?? 24
            return min(max(stored, 6), 168)
        }
        set { UserDefaults.standard.set(min(max(newValue, 6), 168), forKey: cooldownHoursKey) }
    }

    static var dailyHour: Int {
        get {
            let stored = UserDefaults.standard.object(forKey: dailyHourKey) as? Int ?? 22
            return min(max(stored, 0), 23)
        }
        set { UserDefaults.standard.set(min(max(newValue, 0), 23), forKey: dailyHourKey) }
    }

    /// Lưu dạng mảng rawValue để thêm case `BackupScope` về sau không làm vỡ giá trị cũ.
    /// `books` luôn được thêm lại vì mọi nhóm khác tra theo slug của nó.
    static var scopes: Set<BackupScope> {
        get {
            guard let raw = UserDefaults.standard.array(forKey: scopesKey) as? [String] else {
                return defaultScopes
            }
            let parsed = Set(raw.compactMap { BackupScope(rawValue: $0) })
            return parsed.isEmpty ? defaultScopes : parsed.union([.books])
        }
        set {
            let raw = newValue.union([.books]).map { $0.rawValue }.sorted()
            UserDefaults.standard.set(raw, forKey: scopesKey)
        }
    }

    static var lastRunAt: Date? {
        get { UserDefaults.standard.object(forKey: lastRunKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: lastRunKey) }
    }

    /// Cửa mở cho lượt tự động. Nút chạy ngay bỏ qua kết quả của hàm này.
    static func shouldRun(now: Date = Date()) -> Bool {
        guard hasEnabledDestination else { return false }
        guard let last = lastRunAt else { return true }
        switch mode {
        case .cooldown:
            return now.timeIntervalSince(last) >= Double(cooldownHours) * 3600
        case .daily:
            guard let boundary = todayBoundary(now: now) else { return true }
            return now >= boundary && last < boundary
        }
    }

    /// Đánh dấu **lúc bắt đầu** lượt, không phải lúc thành công: một lần thất bại (mất mạng, Drive
    /// từ chối) không được biến mỗi lần mở app thành một lần nén archive vô ích.
    static func markRun(now: Date = Date()) {
        lastRunAt = now
    }

    // MARK: - Cổng "không có gì đổi"

    /// Dấu vân tay (`BackupLibraryFingerprint`) của lượt **thành công trọn vẹn** gần nhất, kèm tên archive
    /// của lượt đó. Chữ cái đầu **viết hoa có chủ đích**: `BackupSettingsArchiver.isExportable` chỉ mang
    /// khoá bắt đầu bằng chữ thường vào archive. Lọt vào khối cài đặt thì chính việc lưu dấu vân tay làm
    /// lần sau lệch — cổng không bao giờ khớp — và máy khôi phục nhận nhầm mốc của máy cũ.
    private static let lastFingerprintKey = "DriveAutoBackupLastFingerprint"
    private static let lastFingerprintArchiveKey = "DriveAutoBackupLastFingerprintArchive"

    /// Lượt theo lịch đã tới kỳ có được bỏ qua không: dấu vân tay phải trùng bản đã lưu **và** archive
    /// tự động của lượt đó vẫn còn trong `backups/` — bản cục bộ là bản duy nhất app tự kiểm chứng được;
    /// người dùng xoá/đổi tên nó (hoặc nó bị dọn) thì chạy lại để có bản mới.
    static func isUnchanged(fingerprint: String) -> Bool {
        let defaults = UserDefaults.standard
        guard defaults.string(forKey: lastFingerprintKey) == fingerprint,
              let archiveName = defaults.string(forKey: lastFingerprintArchiveKey),
              BackupPaths.isAutoBackupFileName(archiveName)
        else { return false }
        let archive = BackupPaths.backupsDirectory.appendingPathComponent(archiveName)
        return FileManager.default.fileExists(atPath: archive.path)
    }

    /// Chỉ gọi sau lượt mà **mọi** đích đang bật đều nhận được archive và không có lỗi nào. Lượt lỗi giữ
    /// nguyên dấu vân tay cũ để lần tới còn chạy lại.
    static func recordSuccessfulRun(fingerprint: String, archiveName: String) {
        UserDefaults.standard.set(fingerprint, forKey: lastFingerprintKey)
        UserDefaults.standard.set(archiveName, forKey: lastFingerprintArchiveKey)
    }

    /// Cửa mở cho **lời nhắc**, không phải cho lượt sao lưu: lượt đã tới kỳ mà Drive chưa đăng nhập
    /// thì im lặng là mất hẳn tín hiệu (dấu hiệu duy nhất còn lại nằm trong Cài đặt), nhưng nhắc mỗi
    /// lần mở app thì thành spam.
    ///
    /// Cố ý **không** dùng `lastRunAt`/`markRun()` cho việc này: một lời nhắc không được tính là một
    /// lượt sao lưu, nếu không thì ngay sau khi đăng nhập lại người dùng còn phải chờ hết cooldown
    /// mới có bản sao lưu đầu tiên.
    static func shouldWarnDriveNotLinked(now: Date = Date()) -> Bool {
        guard let last = UserDefaults.standard.object(forKey: lastLinkWarningKey) as? Date else { return true }
        return now.timeIntervalSince(last) >= linkWarningCooldown
    }

    static func markDriveNotLinkedWarned(now: Date = Date()) {
        UserDefaults.standard.set(now, forKey: lastLinkWarningKey)
    }

    /// Như lời nhắc Drive, cho trường hợp chỉ bật Telegram mà chưa cấu hình (1.3.1224): lượt tự động kiểm cả lúc quay lại
    /// app và mỗi 15 phút, không giãn nhịp thì thành toast lỗi mỗi lượt kiểm.
    static func shouldWarnTelegramNotConfigured(now: Date = Date()) -> Bool {
        guard let last = UserDefaults.standard.object(forKey: lastTelegramWarningKey) as? Date else { return true }
        return now.timeIntervalSince(last) >= linkWarningCooldown
    }

    static func markTelegramNotConfiguredWarned(now: Date = Date()) {
        UserDefaults.standard.set(now, forKey: lastTelegramWarningKey)
    }

    /// Mốc `dailyHour` giờ của **hôm nay** theo lịch/múi giờ máy.
    private static func todayBoundary(now: Date) -> Date? {
        var components = Calendar.current.dateComponents([.year, .month, .day], from: now)
        components.hour = dailyHour
        components.minute = 0
        components.second = 0
        return Calendar.current.date(from: components)
    }
}
