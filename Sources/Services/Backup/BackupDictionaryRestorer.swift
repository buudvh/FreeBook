import Foundation

/// Gộp từ điển từ archive vào từ điển đang có trên máy.
///
/// Custom và từ điển riêng từng truyện dùng lại đúng primitive của app (`parseRecords` →
/// `mergedRecords(isMerge: true)` → `persist`), nên **mục đã xoá đi kèm miễn phí**: tombstone
/// là bản ghi có value rỗng nằm ngay trong file TXT.
public enum BackupDictionaryRestorer {
    public struct Report: Sendable {
        public var customFiles = 0
        public var bookFiles = 0
        public var sharedFiles = 0
        public var skippedSharedFiles = 0
        public var errors: [String] = []
    }

    /// - Parameters:
    ///   - bookIdBySlug: bảng tra ngược từ `library/slugs.json`.
    ///   - overwriteShared: người dùng tick "ghi đè từ điển chung"; mặc định chỉ cài khi máy thiếu.
    public static func restore(
        from extractedDirectory: URL,
        scopes: Set<BackupScope>,
        bookIdBySlug: [String: String],
        overwriteShared: Bool
    ) -> Report {
        var report = Report()
        let translateRoot = TranslationManager.shared.translateDirectory

        if scopes.contains(.dictCustom) {
            for name in BackupPaths.globalDictionaryFiles {
                let entry = "\(BackupPaths.globalDictionaryFolder)/\(name)"
                guard let source = BackupZipArchive.stagedURL(entryName: entry, in: extractedDirectory) else { continue }
                let target = translateRoot.appendingPathComponent(name)
                if merge(source: source, target: target, label: name, into: &report) {
                    report.customFiles += 1
                }
            }
            restoreTTSDictionaries(from: extractedDirectory, into: &report)
        }

        if scopes.contains(.dictBooks) {
            let booksRoot = translateRoot.appendingPathComponent("books", isDirectory: true)
            for (slug, bookId) in bookIdBySlug.sorted(by: { $0.key < $1.key }) {
                for name in BackupPaths.bookDictionaryFiles {
                    let entry = "\(BackupPaths.bookDictionaryFolder(slug: slug))/\(name)"
                    guard let source = BackupZipArchive.stagedURL(entryName: entry, in: extractedDirectory) else { continue }
                    let target = booksRoot.appendingPathComponent(bookId, isDirectory: true)
                        .appendingPathComponent(name)
                    if merge(source: source, target: target, label: "\(bookId)/\(name)", into: &report) {
                        report.bookFiles += 1
                    }
                }
                restoreBookRuleFiles(
                    slug: slug,
                    bookId: bookId,
                    from: extractedDirectory,
                    booksRoot: booksRoot,
                    into: &report
                )
                restoreBookTTSFiles(
                    slug: slug,
                    bookId: bookId,
                    from: extractedDirectory,
                    booksRoot: booksRoot,
                    into: &report
                )
                restoreBookEngineConfigFiles(
                    slug: slug,
                    bookId: bookId,
                    from: extractedDirectory,
                    booksRoot: booksRoot,
                    into: &report
                )
            }
        }

        if scopes.contains(.dictShared) {
            restoreShared(
                from: extractedDirectory,
                translateRoot: translateRoot,
                overwrite: overwriteShared,
                into: &report
            )
        }

        return report
    }

    /// Gộp một file TXT dạng `key=value`. Trả `false` khi có lỗi để người gọi không đếm sai.
    /// Bộ rule riêng và danh sách rule đang tắt của một truyện.
    ///
    /// **Không** dùng `merge(source:target:)` ở trên: hàm đó đi qua `DictionaryTextFileStore` nên (a)
    /// bỏ mọi dòng không có dấu `=` — file tắt sẽ bị ghi rỗng, và (b) sinh lại file theo `key=value`,
    /// làm bộ rule mất comment và mất **thứ tự dòng**, mà thứ tự dòng là tie-break cuối của priority.
    ///
    /// - Bộ rule riêng: trộn theo mẫu, **đè vế phải** của mẫu trùng (`.overwriteExisting`), giữ nguyên
    ///   thứ tự dòng bản trên máy.
    /// - File tắt: **hợp tập** mẫu, đúng nguyên tắc "khôi phục chỉ thêm, không xoá".
    private static func restoreBookRuleFiles(
        slug: String,
        bookId: String,
        from extractedDirectory: URL,
        booksRoot: URL,
        into report: inout Report
    ) {
        let folder = BackupPaths.bookDictionaryFolder(slug: slug)

        if let source = BackupZipArchive.stagedURL(
            entryName: "\(folder)/\(QuickTranslationRuleBookStore.ruleFileName)",
            in: extractedDirectory
        ), let text = try? String(contentsOf: source, encoding: .utf8) {
            switch QuickTranslationRuleBookStore.shared.importRules(
                text: text,
                mode: .overwriteExisting,
                bookId: bookId,
                notifiesObservers: false
            ) {
            case .success:
                report.bookFiles += 1
            case .rejected(let issues):
                report.errors.append("Rule riêng \(bookId): \(issues.count) dòng lỗi nặng, giữ bộ đang dùng")
            case .failure(let message):
                report.errors.append("Rule riêng \(bookId): \(message)")
            }
        }

        if let source = BackupZipArchive.stagedURL(
            entryName: "\(folder)/\(QuickTranslationRuleDisableStore.fileName)",
            in: extractedDirectory
        ), let text = try? String(contentsOf: source, encoding: .utf8) {
            let patterns = QuickTranslationRuleDisableFile.parse(text)
            if !patterns.isEmpty {
                switch QuickTranslationRuleDisableStore.shared.merge(patterns: patterns, into: .book(bookId)) {
                case .success:
                    report.bookFiles += 1
                case .failure(let message):
                    report.errors.append("Rule đã tắt \(bookId): \(message)")
                }
            }
        }
    }

    private static func merge(source: URL, target: URL, label: String, into report: inout Report) -> Bool {
        do {
            let imported = try DictionaryTextFileStore.parseRecords(from: source)
            let existing = FileManager.default.fileExists(atPath: target.path)
                ? ((try? DictionaryTextFileStore.parseRecords(from: target)) ?? [])
                : []
            let merged = DictionaryTextFileStore.mergedRecords(
                imported: imported,
                existing: existing,
                isMerge: true
            )
            try DictionaryTextFileStore.persist(records: merged, to: target)
            return true
        } catch {
            report.errors.append("Từ điển \(label): \(error.localizedDescription)")
            return false
        }
    }

    // MARK: - Bộ tiền xử lý TTS (`FreeBook/TTS/`)

    /// Phục hồi từ điển phiên âm cá nhân của NghiTTS (`non-vietnamese-words.plist`), bảng viết tắt
    /// (`acronyms.plist`) và luật thay ký tự (`character_replacements.json`).
    ///
    /// Không dùng được `DictionaryTextFileStore.merge`: primitive đó chỉ hiểu TXT `key=value`, còn
    /// đây là plist XML và JSON. **Chọn gộp theo key thay vì ghi đè nguyên file**, vì đây là dữ liệu
    /// người dùng tự nhập dần trên nhiều máy — ghi đè sẽ xoá trắng phần chỉ có ở máy đang phục hồi,
    /// trái với nguyên tắc "khôi phục chỉ thêm, không xoá" của phân hệ này. Đổi lại, plist **không
    /// có tombstone** như TXT nên một từ đã xoá có thể sống lại nếu bản sao lưu cũ hơn — chấp nhận
    /// được vì xoá lại một từ rẻ hơn nhập lại cả từ điển.
    ///
    /// Số file phục hồi được cộng vào `Report.customFiles` (không thêm field mới để giữ nguyên
    /// `Report` cho các call site ngoài file này).
    private static func restoreTTSDictionaries(from extractedDirectory: URL, into report: inout Report) {
        let root = BackupPaths.ttsDictionaryDirectory
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)

        var restoredPlists = 0
        var restoredRules = false

        for name in BackupPaths.ttsDictionaryFiles {
            let entry = "\(BackupPaths.ttsDictionaryFolder)/\(name)"
            guard let source = BackupZipArchive.stagedURL(entryName: entry, in: extractedDirectory) else { continue }
            let target = root.appendingPathComponent(name)

            if name == TTSToolPhoneticDictionary.fileName {
                guard TTSToolPhoneticDictionary.shared.mergeBackup(from: source) else {
                    report.errors.append("Từ điển TTS \(name): nội dung không phải plist theo trình đọc")
                    continue
                }
                report.customFiles += 1
            } else if name.hasSuffix(".plist") {
                guard mergeStringPlist(source: source, target: target, label: name, into: &report) else { continue }
                report.customFiles += 1
                restoredPlists += 1
            } else {
                guard mergeReplacementRules(source: source, target: target, label: name, into: &report) else { continue }
                report.customFiles += 1
                restoredRules = true
            }
        }

        guard restoredPlists > 0 || restoredRules else { return }
        AppLogger.shared.log(
            "♻️ [Restore] Từ điển phiên âm NghiTTS: \(restoredPlists) plist"
            + (restoredRules ? " + luật thay ký tự" : "")
        )

        // Bộ nhớ trong của `TextPreprocessor` (actor) và `TTSReplacementManager` vẫn giữ bản cũ đọc
        // lúc khởi động — phải nạp lại, nếu không lượt đọc TTS kế tiếp vẫn dùng từ điển cũ.
        if restoredPlists > 0 {
            Task { await TextPreprocessor.shared.loadResources() }
            // Từ điển vtts (1.3.1041) cũng giữ bản trong RAM — nạp lại cùng lượt (rẻ: một plist nhỏ).
            Task { await VttsPhoneticDictionary.shared.loadResources() }
            Task { await ViPocketPhoneticDictionary.shared.loadResources() }
            Task { await VietTinyPhoneticDictionary.shared.loadResources() }
            Task { await DongLaoPhoneticDictionary.shared.loadResources() }
        }
        if restoredRules {
            Task { @MainActor in TTSReplacementManager.shared.loadRules() }
        }
    }

    /// Khôi phục rule **thay thế ký tự TTS riêng của truyện**.
    ///
    /// Tái dùng `mergeReplacementRules` — hàm gộp **đúng kiểu JSON** đã dùng cho file chung, nên không có
    /// logic gộp mới nào ở đây. Sau khi ghi phải nạp lại cache của `TTSReplacementManager` cho **đúng
    /// truyện**, nếu không lượt đọc kế tiếp vẫn dùng bản đọc lúc khởi động.
    private static func restoreBookTTSFiles(
        slug: String,
        bookId: String,
        from extractedDirectory: URL,
        booksRoot: URL,
        into report: inout Report
    ) {
        let folder = BackupPaths.bookDictionaryFolder(slug: slug)
        for name in BackupPaths.bookTTSFiles {
            let entry = "\(folder)/\(name)"
            guard let source = BackupZipArchive.stagedURL(entryName: entry, in: extractedDirectory) else { continue }
            let directory = booksRoot.appendingPathComponent(bookId, isDirectory: true)
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let target = directory.appendingPathComponent(name)
            guard mergeReplacementRules(source: source, target: target, label: "\(bookId)/\(name)", into: &report) else {
                continue
            }
            report.bookFiles += 1
            Task { @MainActor in TTSReplacementManager.shared.loadRules(bookId: bookId) }
        }
    }

    /// Khôi phục **nguyên văn** cấu hình engine rule riêng của truyện (`QuickTranslateEngineConfig.json`: thứ tự
    /// ưu tiên, công tắc token riêng, bộ ngoặc riêng). Là một bản cấu hình chứ không phải danh sách mục nên
    /// không gộp: bản trong archive thay bản trên máy. Nội dung không phải object JSON thì giữ bản đang có.
    ///
    /// Ghi xong dọn cache RAM của `QuickTranslationBookEngineConfigStore` cho đúng truyện, và đếm vào
    /// `report.bookFiles` để `BackupRestoreWorker` phát `notifyDictionariesDidUpdate` (dọn cache dịch).
    private static func restoreBookEngineConfigFiles(
        slug: String,
        bookId: String,
        from extractedDirectory: URL,
        booksRoot: URL,
        into report: inout Report
    ) {
        let folder = BackupPaths.bookDictionaryFolder(slug: slug)
        for name in BackupPaths.bookEngineConfigFiles {
            let entry = "\(folder)/\(name)"
            guard let source = BackupZipArchive.stagedURL(entryName: entry, in: extractedDirectory) else { continue }
            do {
                let data = try Data(contentsOf: source)
                guard (try? JSONSerialization.jsonObject(with: data)) is [String: Any] else {
                    report.errors.append("Cấu hình rule riêng \(bookId): nội dung không phải JSON hợp lệ, giữ bản đang dùng")
                    continue
                }
                let directory = booksRoot.appendingPathComponent(bookId, isDirectory: true)
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try data.write(to: directory.appendingPathComponent(name), options: .atomic)
                report.bookFiles += 1
            } catch {
                report.errors.append("Cấu hình rule riêng \(bookId): \(error.localizedDescription)")
            }
        }
        QuickTranslationBookEngineConfigStore.shared.invalidate(bookId: bookId)
    }

    /// Gộp một plist `[String: String]`: entry của archive ghi đè key trùng, key chỉ có trên máy
    /// được giữ nguyên. Trả `false` khi không đọc/ghi được để người gọi không đếm sai.
    private static func mergeStringPlist(source: URL, target: URL, label: String, into report: inout Report) -> Bool {
        guard let imported = readStringPlist(at: source) else {
            report.errors.append("Từ điển TTS \(label): nội dung không phải plist chuỗi–chuỗi")
            return false
        }

        var merged = readStringPlist(at: target) ?? [:]
        for (key, value) in imported { merged[key] = value }

        do {
            let data = try PropertyListSerialization.data(fromPropertyList: merged, format: .xml, options: 0)
            try data.write(to: target, options: .atomic)
            return true
        } catch {
            report.errors.append("Từ điển TTS \(label): \(error.localizedDescription)")
            return false
        }
    }

    private static func readStringPlist(at url: URL) -> [String: String]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        return plist as? [String: String]
    }

    /// Gộp `character_replacements.json`. Luật là **mảng có thứ tự áp dụng**, nên giữ nguyên thứ tự
    /// bản trên máy rồi nối các luật chỉ có trong archive vào cuối — đúng ngữ nghĩa
    /// `TTSReplacementManager.importRules(mode: .merge)` (trùng `pattern` thì giữ bản của máy).
    /// Không đọc được cấu trúc (file lỗi hoặc schema khác) thì ghi đè nguyên file của archive.
    private static func mergeReplacementRules(source: URL, target: URL, label: String, into report: inout Report) -> Bool {
        do {
            let importedData = try Data(contentsOf: source)
            let decoder = JSONDecoder()

            guard let imported = try? decoder.decode([TTSReplacementRule].self, from: importedData) else {
                try importedData.write(to: target, options: .atomic)
                return true
            }

            guard let existingData = try? Data(contentsOf: target),
                  let existing = try? decoder.decode([TTSReplacementRule].self, from: existingData)
            else {
                try importedData.write(to: target, options: .atomic)
                return true
            }

            var merged = existing
            // Trùng mẫu so không phân biệt hoa thường (1.3.978) — cùng luật với lúc đọc.
            let existingPatterns = Set(existing.map(\.matchKey))
            merged.append(contentsOf: imported.filter { !existingPatterns.contains($0.matchKey) })

            let data = try JSONEncoder().encode(merged)
            try data.write(to: target, options: .atomic)
            return true
        } catch {
            report.errors.append("Luật thay ký tự TTS \(label): \(error.localizedDescription)")
            return false
        }
    }

    private static func restoreShared(
        from extractedDirectory: URL,
        translateRoot: URL,
        overwrite: Bool,
        into report: inout Report
    ) {
        let folder = extractedDirectory.appendingPathComponent(BackupPaths.sharedDictionaryFolder, isDirectory: true)
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return }

        for name in names.sorted() {
            // Bản sao lưu cũ còn từ điển LuatNhan (đã gỡ khỏi dịch QT): bỏ qua, không chép, không báo lỗi.
            if LuatNhanRetirement.legacyFileNames.contains(name) { continue }
            let source = folder.appendingPathComponent(name)
            let target = translateRoot.appendingPathComponent(name)

            // Không ghi đè: bỏ qua nếu máy đã có bản `.dat` hoặc `.txt` cùng gốc tên, vì hai bản
            // là cùng dữ liệu và loader ưu tiên `.dat` — cài thêm sẽ che mất bản của người dùng.
            if !overwrite, hasLocalVariant(of: name, in: translateRoot) {
                report.skippedSharedFiles += 1
                continue
            }

            do {
                if FileManager.default.fileExists(atPath: target.path) {
                    try FileManager.default.removeItem(at: target)
                }
                try FileManager.default.copyItem(at: source, to: target)
                report.sharedFiles += 1
            } catch {
                report.errors.append("Từ điển chung \(name): \(error.localizedDescription)")
            }
        }
    }

    private static func hasLocalVariant(of name: String, in translateRoot: URL) -> Bool {
        let base = (name as NSString).deletingPathExtension
        for candidate in ["\(base).dat", "\(base).txt"]
        where FileManager.default.fileExists(atPath: translateRoot.appendingPathComponent(candidate).path) {
            return true
        }
        return false
    }
}
