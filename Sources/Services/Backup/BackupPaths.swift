import Foundation

/// Nơi duy nhất biết tên entry trong archive và đường dẫn thư mục làm việc của phân hệ backup.
/// Cả `BackupExportWorker` và `BackupRestoreWorker` tra ở đây để hai chiều không lệch tên.
public enum BackupPaths {
    public static let fileExtension = "fbbackup"

    // MARK: - Tên entry trong archive

    public static let manifest = "manifest.json"
    public static let slugs = "library/slugs.json"
    public static let books = "library/books.json"
    /// Bộ sưu tập + danh sách `bookId` thành viên. **Đi kèm nhóm `.books`**, không có `BackupScope`
    /// riêng: rawValue của scope được ghi vào `manifest.scopes` nên thêm case mới làm bản app cũ
    /// decode manifest lỗi. File thiếu (archive tạo trước 1.3.328) chỉ đơn giản là không có bộ nào.
    public static let collections = "library/collections.json"
    /// Playlist nhạc / video (`BackupPlaylistArchiver`). **Đi kèm nhóm `.books`**, không có `BackupScope` riêng (cùng lý
    /// do `collections`). Archive tạo trước 1.3.802 không có file này.
    public static let playlists = "library/playlists.json"
    /// Giọng clone và giọng `.vtts` tự nhập (`BackupVoiceArchiver`), luôn đi kèm như `playlists`.
    static let voicesFolder = "voices"
    /// Dấu trang + ghi chú theo truyện (`BackupAnnotationArchiver`, 1.3.1040), đi kèm nhóm `.books` như `playlists`.
    public static let annotations = "library/annotations.json"
    /// Số liệu đọc / nghe (`BackupReadingStatsArchiver`, 1.3.1448), đi kèm nhóm `.books` như `annotations`.
    public static let readingStats = "library/reading_stats.json"
    public static let repositories = "library/repositories.json"
    public static let extensions = "library/extensions.json"
    /// `localStorage` của tiện ích (`[packageId: [key: value]]`), chỉ các tiện ích có trong `extensions.json`.
    /// **Đi kèm nhóm `.extensions`**, không có `BackupScope` riêng (cùng lý do `collections`). File thiếu
    /// (archive tạo trước khi có extension store JSON) thì bỏ qua.
    public static let extensionLocalStorage = "library/extension_local_storage.json"

    public static func chapters(slug: String) -> String { "chapters/\(slug).json" }
    public static func content(slug: String) -> String { "content/\(slug).bin" }
    /// Ảnh bìa nằm trong `covers/` như file gốc trên máy (`ImageCacheManager` luôn ghi JPEG).
    public static func cover(slug: String) -> String { "covers/\(slug).jpg" }
    /// Thư mục kiểu cũ của một tiện ích trong archive (bản ghi chưa chuyển sang bố cục một file, và archive cũ).
    public static func extensionFolder(packageId: String) -> String { "extensions/\(packageId)" }
    /// Entry của một gói một file theo `Extension.folder`: `extensions/js/<id>.json` / `extensions/legado/<id>.json`.
    public static func extensionPackageEntry(folder: String) -> String { "extensions/\(folder)" }

    /// Gói của một tiện ích trên máy + tên entry trong archive — **một** định nghĩa cho cả export lẫn vân tay sao lưu.
    /// `folder` là file gói ⇒ file đó; bản ghi chưa chuyển ⇒ cả thư mục `extensions/<packageId>/` như trước. `nil` khi
    /// `folder` rỗng (chưa cài).
    public static func extensionPackage(packageId: String, folder: String) -> (url: URL, entryName: String, isFile: Bool)? {
        let trimmed = folder.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if ExtensionFolderLocator.isPackageFileFolder(trimmed) {
            let url = URL(fileURLWithPath: ExtensionFolderLocator.absolutePath(forFolder: trimmed))
            return (url, extensionPackageEntry(folder: trimmed), true)
        }
        let directory = ExtensionFolderLocator.extensionsRoot.appendingPathComponent(packageId, isDirectory: true)
        return (directory, extensionFolder(packageId: packageId), false)
    }

    public static let globalDictionaryFolder = "dict/global"
    public static let sharedDictionaryFolder = "dict/shared"
    public static func bookDictionaryFolder(slug: String) -> String { "dict/books/\(slug)" }

    /// Custom VietPhrase/Names dùng chung — tombstone (value rỗng) nằm ngay trong hai file này.
    public static let globalDictionaryFiles = ["CustomVietPhrase.txt", "CustomNames.txt"]

    /// Từ điển riêng của một truyện, nằm ở `translate/books/<bookId>/`. Nguồn khai là
    /// `TranslationManager` để danh sách file riêng truyện chỉ có **một** chỗ.
    public static let bookDictionaryFiles = TranslationManager.bookScopedDictionaryTextFiles

    /// Bộ rule riêng + danh sách rule đang tắt của truyện. **Không** gộp vào `bookDictionaryFiles`:
    /// vòng khôi phục của nhóm đó trộn bằng `DictionaryTextFileStore.parseRecords`, hàm này bỏ mọi
    /// dòng không có dấu `=` (⇒ file tắt bị ghi rỗng) và sinh lại file theo `key=value` (⇒ bộ rule
    /// mất comment và mất thứ tự dòng, mà thứ tự dòng là tie-break cuối của priority).
    public static let bookRuleFiles = TranslationManager.bookScopedRuleFiles

    /// Rule **thay thế ký tự TTS** riêng của truyện (JSON). Cũng **không** gộp vào `bookDictionaryFiles` —
    /// cùng lý do như `bookRuleFiles`: vòng khôi phục nhóm đó parse `key=value` và sẽ **phá JSON**.
    public static let bookTTSFiles = TranslationManager.bookScopedTTSFiles

    /// Cấu hình engine rule riêng của truyện (`QuickTranslateEngineConfig.json`: thứ tự ưu tiên, công tắc token
    /// riêng, bộ ngoặc riêng — 1.3.692; trước đó file này **không** được sao lưu). JSON nên đi vòng riêng như
    /// `bookTTSFiles`; khôi phục **ghi đè nguyên văn** (một bản cấu hình, không có gì để gộp).
    public static let bookEngineConfigFiles = TranslationManager.bookScopedEngineConfigFiles

    /// Từ điển chung dạng nhị phân. Chỉ lấy `<Name>.txt` khi **không** có `.dat` cùng tên
    /// để tránh nhân đôi vài chục MB. LuatNhan đã gỡ khỏi dịch QT — không còn sao lưu; bản sao lưu cũ có nó thì
    /// khôi phục bỏ qua (`LuatNhanRetirement.legacyFileNames`).
    public static let sharedDictionaryDatFiles = ["VietPhrase.dat", "Names.dat", "Pronouns.dat"]
    public static let sharedDictionaryTextFiles = ["VietPhrase.txt", "Names.txt", "Pronouns.txt"]
    /// Không có bản `.dat`, luôn lấy nguyên file text.
    public static let sharedDictionaryAlwaysFiles = ["ChinesePhienAmWords.txt"]

    /// Bộ tiền xử lý TTS (từ điển phiên âm cá nhân của NghiTTS + viết tắt + luật thay ký tự).
    /// Nằm ở `FreeBook/TTS/` chứ không thuộc `translate/`, nhưng **đi kèm nhóm `.dictCustom`**:
    /// `BackupScope` là `Codable` và rawValue được ghi vào `manifest.scopes`, thêm case mới sẽ
    /// làm bản app cũ decode manifest lỗi.
    public static let ttsDictionaryFolder = "dict/tts"
    public static let ttsDictionaryFiles = [
        "non-vietnamese-words.plist",
        "acronyms.plist",
        "character_replacements.json",
        // Từ điển phiên âm **riêng của VieNeu** (tiếng Nhật) — cùng thư mục `FreeBook/TTS/`, nên đi kèm
        // nhóm `.dictCustom` như ba file trên; `BackupDictionaryArchiver`/`Restorer` đã lặp theo danh sách
        // này nên không phải sửa gì thêm.
        VieNeuJapaneseDictionary.fileName,
        // Từ điển phiên âm **riêng của vtts** (1.3.1041) — cùng thư mục, cùng nhóm.
        VttsPhoneticDictionary.fileName,
        // Từ điển phiên âm **riêng của ViPocket** — cùng thư mục, cùng nhóm.
        ViPocketPhoneticDictionary.fileName,
        // Từ điển phiên âm **riêng của VietTiny** — cùng thư mục, cùng nhóm.
        VietTinyPhoneticDictionary.fileName,
        // Từ điển phiên âm **riêng của DongLao** — cùng thư mục, cùng nhóm.
        DongLaoPhoneticDictionary.fileName,
        // Từ điển phiên âm riêng của Siri / Google / TTS tiện ích (1.3.1211) — plist **lồng** theo trình đọc, khôi phục
        // bằng `TTSToolPhoneticDictionary.mergeBackup` (không qua bộ gộp plist chuỗi–chuỗi).
        TTSToolPhoneticDictionary.fileName
    ]

    /// Cài đặt & cấu hình của app (`UserDefaults`), dạng plist nhị phân. **Không** thuộc nhóm nào:
    /// luôn được ghi vào archive vì chỉ vài KB, còn phía khôi phục bật/tắt bằng
    /// `BackupRestoreWorker.Options.restoreSettings`. Lý do không thêm `BackupScope`: xem
    /// `ttsDictionaryFolder` ở trên.
    public static let settings = "settings/user_defaults.plist"

    /// Cấu hình dạng **file rời** (không nằm trong `UserDefaults`, cũng không phải từ điển): quy tắc
    /// nhận diện mục lục ở `translate/toc_rules.json` và danh sách công cụ tra cứu nhanh. Đi cùng
    /// công tắc `restoreSettings` như khối cài đặt, và cũng **không** thêm `BackupScope` mới.
    public static let tocRules = "config/toc_rules.json"
    public static let searchEngines = "config/search_engines.json"
    public static let tocRulesFileName = "toc_rules.json"

    /// Bộ rule dịch Quick Translate đang có trên máy (`translate/QuickTranslateRules.txt`). Bộ rule
    /// **không** đi kèm app — người dùng tải từ HuggingFace hoặc nhập file — nên nó là dữ liệu người
    /// dùng và phải vào archive. Đi cùng công tắc `restoreSettings`, **không** thêm `BackupScope` mới.
    public static let quickTranslateRules = "config/QuickTranslateRules.txt"
    public static let quickTranslateRulesFileName = "QuickTranslateRules.txt"

    /// Danh sách rule **đang tắt** ở phạm vi chung (`translate/QuickTranslateRulesDisabled.txt`).
    /// Rule đã tắt là lựa chọn của người dùng nên phải đi theo archive, cùng nguyên tắc "quy tắc mục
    /// lục đã tắt cũng phải sao lưu". Chiều khôi phục **hợp tập** mẫu, không ghi đè.
    public static let quickTranslateRulesDisabled = "config/QuickTranslateRulesDisabled.txt"

    /// Bộ rule **tên chương** (1.3.683, `translate/QuickTranslateChapterRules.txt`) và danh sách rule tắt của
    /// bộ đó (`translate/QuickTranslateChapterRulesDisabled.txt`). Cùng công tắc `restoreSettings` và cùng
    /// cách khôi phục như bộ chung: file rule thay toàn bộ, file tắt hợp tập.
    public static let quickTranslateChapterRules = "config/QuickTranslateChapterRules.txt"
    public static let quickTranslateChapterRulesDisabled = "config/QuickTranslateChapterRulesDisabled.txt"

    /// Thư mục chứa trí nhớ AI (global memory và memory theo sách).
    public static let aiMemoryFolder = "config/ai_memory"

    // MARK: - Thư mục trên máy

    private static var applicationSupport: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }

    /// Nơi giữ các file `.fbbackup` tạo trong app (`Documents/Backups/`, xem `BackupFolder`).
    public static var backupsDirectory: URL { BackupFolder.current() }

    /// Nơi `TextPreprocessor` / `TTSReplacementManager` giữ từ điển phiên âm cá nhân và luật thay
    /// ký tự. Getter chỉ dựng đường dẫn, **không** tạo thư mục — phía phục hồi tự tạo khi cần.
    public static var ttsDictionaryDirectory: URL {
        applicationSupport.appendingPathComponent("FreeBook/TTS", isDirectory: true)
    }

    /// Nơi `BookAIMemoryStore` lưu trữ các file ghi chú trí nhớ của AI.
    public static var aiMemoryDirectory: URL {
        applicationSupport.appendingPathComponent("ai_memory", isDirectory: true)
    }

    /// Thư mục tạm dùng làm staging khi nén / giải nén. Người gọi chịu trách nhiệm xoá.
    public static func makeWorkingDirectory(prefix: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    public static func makeBackupFileName(at date: Date = Date()) -> String {
        return "\(manualBackupPrefix)\(timestamp(at: date)).\(fileExtension)"
    }

    /// Tiền tố phân biệt bản do **lượt tự động** tạo. Việc dọn bản cũ (cả trên máy và trên Drive)
    /// chỉ được chạm vào file có tiền tố này — bản người dùng tự tạo/đổi tên không bao giờ bị xoá hộ.
    public static let autoBackupPrefix = "freebook-auto-"
    private static let manualBackupPrefix = "freebook-"

    public static func makeAutoBackupFileName(at date: Date = Date()) -> String {
        return "\(autoBackupPrefix)\(timestamp(at: date)).\(fileExtension)"
    }

    public static func isAutoBackupFileName(_ name: String) -> Bool {
        name.hasPrefix(autoBackupPrefix) && name.lowercased().hasSuffix(".\(fileExtension)")
    }

    private static func timestamp(at date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: date)
    }

    /// Dung lượng thật của một file (0 nếu không đọc được).
    public static func fileSize(at url: URL) -> Int64 {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        return Int64(values?.fileSize ?? 0)
    }

    /// Tổng dung lượng một cây thư mục, dùng cho phần ước tính dung lượng nhóm trong UI.
    public static func directorySize(at url: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        var total: Int64 = 0
        for case let item as URL in enumerator {
            let values = try? item.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values?.isRegularFile == true else { continue }
            total += Int64(values?.fileSize ?? 0)
        }
        return total
    }
}
