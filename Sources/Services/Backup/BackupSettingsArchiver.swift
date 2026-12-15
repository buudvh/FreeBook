import Foundation

/// Sao lưu / phục hồi **cài đặt & cấu hình** của app — tức phần `UserDefaults` do app tự ghi
/// (`@AppStorage` và mọi `UserDefaults.standard.set`).
///
/// Cố ý **không** gắn với một `BackupScope` mới: `BackupManifest.scopes` là `[BackupScope]` decode
/// nghiêm ngặt, thêm case mới sẽ làm bản app cũ đọc `manifest.json` lỗi hoàn toàn. Vì vậy khối cài
/// đặt luôn được ghi vào archive (chỉ vài KB) và phía khôi phục bật/tắt bằng
/// `BackupRestoreWorker.Options.restoreSettings`.
///
/// Dùng plist nhị phân thay vì JSON vì `UserDefaults` chứa cả `Bool`/`Int`/`Double`/`Date`/`Data`/
/// mảng/từ điển — plist giữ đúng kiểu, JSON thì làm `Bool` thành số và mất `Date`/`Data`.
public enum BackupSettingsArchiver {
    public struct Report: Sendable {
        public var restoredKeys: Int = 0
        public var errors: [String] = []

        public init() {}
    }

    // MARK: - Lọc khoá

    /// Khoá không bao giờ được sao lưu, kèm lý do:
    /// - hai khoá đầu là **bí mật/định danh OAuth** của riêng máy đó;
    /// - `ttsExtensionLocalPath` là đường dẫn **tuyệt đối** chứa UUID container của máy cũ. Từ 1.3.530 app không
    ///   còn ghi khoá này (TTS tiện ích suy đường dẫn từ `packageId`, `TTSManager+ExtensionPath`) — vẫn chặn để
    ///   khoá sót trên máy chưa dọn không đi vào backup;
    /// - ba mốc `...LastRunAt` / `LastBatchAt` quyết định lần chạy nền kế tiếp: mang mốc của máy cũ
    ///   sang sẽ làm lượt tự động chạy sai thời điểm;
    /// - hai hàng đợi `failed_*` là việc dở của riêng máy đó;
    /// - `ReaderSessionRestoreStore.pendingAttemptKey`: cờ chống vòng lặp crash của một lần chạy — mang sang máy khác
    ///   làm lượt mở lại mục gần nhất đầu tiên bị bỏ qua;
    /// - `custom_search_engines` do `BackupConfigArchiver` sở hữu (entry `config/search_engines.json`)
    ///   để phục hồi **gộp** được từng công cụ; để ở đây thì cả mảng bị ghi đè, xoá mất công cụ chỉ
    ///   có trên máy đang phục hồi.
    /// - `LuatNhanRetirement.legacySettingKey`: công tắc của từ điển LuatNhan đã gỡ — khôi phục bản cũ không ghi lại khoá.
    /// - `GoogleTTSRetirement.legacySettingKeys` + `perToolSettingKeys`: khoá của trình đọc Google TTS đã gỡ (gồm ô API key
    ///   cá nhân — vốn đã chặn vì là bí mật).
    /// - `SiriShortcutTTSRetirement.legacySettingKeys`: khoá của trình đọc "Siri giọng hay (Phím tắt)" đã gỡ (1.3.1303).
    /// - `TTSBookVoiceStore.transientKeys`: dấu đang áp giọng riêng theo truyện + bản dự phòng khoá chung của máy này.
    private static let deniedKeys: Set<String> = Set([
        "googleDriveClientId",
        "telegramBotToken",
        "ttsExtensionLocalPath",
        "driveAutoBackupLastRunAt",
        "driveAutoBackupLastLinkWarningAt",
        "staleBookCleanupLastRunAt",
        "newChapterLastBatchAt",
        "failed_file_deletions_queue",
        "failed_chapterstore_deletions_queue",
        SearchEngine.storageKey,
        ReaderSessionRestoreStore.pendingAttemptKey,
        LuatNhanRetirement.legacySettingKey
    ]).union(GoogleTTSRetirement.legacySettingKeys).union(GoogleTTSRetirement.perToolSettingKeys)
        .union(SiriShortcutTTSRetirement.legacySettingKeys)
        .union(TTSBookVoiceStore.transientKeys)

    /// Tiền tố bị loại:
    /// - `lastChapterIndex_` / `lastParagraphIndex_`: tiến độ đọc, do nhóm `.books` (bảng SwiftData)
    ///   sở hữu — phục hồi từ đây sẽ đá nhau với bản trong thư viện;
    /// - `failed_file_deletions_retry_count_`: đếm lần thử xoá file của riêng máy đó;
    /// - `ttsSleepTimer`: trạng thái hẹn giờ của phiên phát, không phải cấu hình;
    /// - `LegacyExtensionSQLiteMigrator.storageKeyPrefix` (mục cuối): `localStorage` kiểu cũ của tiện ích, khoá theo md5 đường dẫn tuyệt đối — vô dụng
    ///   trên máy khác/sau khi đổi gốc thư mục. `localStorage` giờ nằm ở `ExtensionLocalStorageStore` và đi theo
    ///   nhóm `.extensions` (`BackupPaths.extensionLocalStorage`); chặn cả hai chiều để archive cũ không ghi lại rác.
    private static let deniedKeyPrefixes = [
        "lastChapterIndex_",
        "lastParagraphIndex_",
        "failed_file_deletions_retry_count_",
        "ttsSleepTimer",
        "vbook_ext_storage_"
    ]

    /// Tiền tố của khoá do hệ thống ghi vào cùng domain (`com.apple.*`, `kCF*`). Các khoá hệ thống
    /// còn lại đều bắt đầu bằng chữ in hoa (`Apple*`, `NS*`, `WebKit*`, `PK*`…) nên bị chặn bởi luật
    /// "chữ đầu phải là chữ thường" ở `isExportable`.
    private static let systemKeyPrefixes = ["com.apple.", "kCF"]

    /// Danh sách khoá tường minh được phép sao lưu dù viết hoa chữ cái đầu.
    private static let explicitAllowedKeys: Set<String> = [
        "FreeBook_AI_Configuration_V1"
    ]

    /// Khoá của app luôn là camelCase hoặc snake_case bắt đầu bằng chữ thường; đây là ranh giới rẻ
    /// nhất để không mang theo rác của hệ thống. Thêm khoá cài đặt mới thì tự động được sao lưu.
    static func isExportable(key: String) -> Bool {
        if explicitAllowedKeys.contains(key) { return true }
        guard let first = key.first, first.isASCII, first.isLowercase else { return false }
        if deniedKeys.contains(key) { return false }
        if systemKeyPrefixes.contains(where: { key.hasPrefix($0) }) { return false }
        if deniedKeyPrefixes.contains(where: { key.hasPrefix($0) }) { return false }
        return true
    }

    /// Ảnh chụp phần `UserDefaults` được phép mang đi. Giá trị nào không hợp lệ với plist thì bỏ
    /// qua thay vì để `PropertyListSerialization` bắn exception ObjC (không catch được bằng `try`).
    static func exportableSnapshot() -> [String: Any] {
        var snapshot: [String: Any] = [:]
        for (key, value) in UserDefaults.standard.dictionaryRepresentation() where isExportable(key: key) {
            guard PropertyListSerialization.propertyList(["value": value], isValidFor: .binary) else { continue }
            snapshot[key] = value
        }
        // Đang áp giọng riêng theo truyện: khoá chung của TTS mang giá trị của truyện ⇒ ghi giá trị chung thật (bản dự phòng).
        if let backup = TTSBookVoiceStore.shared.globalBackup() {
            for name in backup.names where isExportable(key: name) {
                if let value = backup.values[name],
                   PropertyListSerialization.propertyList(["value": value], isValidFor: .binary) {
                    snapshot[name] = value
                } else {
                    snapshot.removeValue(forKey: name)
                }
            }
        }
        return snapshot
    }

    // MARK: - Hai chiều

    /// Ghi khối cài đặt vào staging. Trả về số khoá đã ghi (0 nếu không có gì để ghi).
    public static func stage(into staging: URL) throws -> Int {
        let snapshot = exportableSnapshot()
        guard !snapshot.isEmpty else { return 0 }

        let data = try PropertyListSerialization.data(
            fromPropertyList: snapshot,
            format: .binary,
            options: 0
        )
        try BackupZipArchive.stage(data: data, entryName: BackupPaths.settings, in: staging)
        AppLogger.shared.log("💾 [Backup] Đã sao lưu \(snapshot.count) khoá cài đặt")
        return snapshot.count
    }

    /// Ghi các khoá trong archive vào `UserDefaults` hiện tại (ghi đè khoá cùng tên, không xoá khoá
    /// mà archive không có). Archive cũ không chứa entry này thì trả về báo cáo rỗng.
    public static func restore(from directory: URL) -> Report {
        var report = Report()
        guard let data = BackupZipArchive.readStaged(entryName: BackupPaths.settings, in: directory) else {
            return report
        }

        let object = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        guard let stored = object as? [String: Any] else {
            report.errors.append("Không đọc được khối cài đặt trong bản sao lưu")
            return report
        }

        // Đang áp giọng riêng theo truyện ⇒ rời truyện trước (khoá chung về như cũ) để khoá khôi phục là cài đặt chung, không
        // bị lần rời truyện sau ghi đè bằng bản dự phòng cũ.
        if let bookId = TTSBookVoiceStore.shared.endOverride() {
            AppLogger.shared.log("♻️ [Restore] Rời giọng riêng của bookId=\(bookId) trước khi phục hồi cài đặt")
        }
        let defaults = UserDefaults.standard
        // Lọc lại lần nữa ở chiều đọc: file có thể do bản app khác tạo, không tin danh sách của nó.
        for (key, value) in stored where isExportable(key: key) {
            // `ttsTool` = Google TTS / "Siri giọng hay (Phím tắt)" (đã gỡ) của bản sao lưu cũ ⇒ vtts.
            let restored = SiriShortcutTTSRetirement.restoredValue(
                GoogleTTSRetirement.restoredValue(value, forKey: key), forKey: key)
            defaults.set(restored, forKey: key)
            report.restoredKeys += 1
        }

        if report.restoredKeys > 0 {
            AppLogger.shared.log("♻️ [Restore] Đã phục hồi \(report.restoredKeys) khoá cài đặt")
        }
        return report
    }
}
