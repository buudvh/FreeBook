import Foundation

/// Nhập file gộp `VietPhraseMerged.txt` vào **VietPhrase gốc** (`VietPhrase.dat`) rồi xoá lớp sửa đổi Chung
/// (`CustomVietPhrase.txt`: từ chỉnh sửa + từ đã xoá đã nằm trong file gộp) — **có khôi phục** (1.3.1216, anh Bửu: "khi bấm
/// gộp từ điển hãy tự động nhập vào vp mới luôn giúp tôi, nhớ có cơ chế rollback nếu lỗi nhé").
///
/// Chỉ gọi qua hàng đợi `GlobalDictionaryEditor.importMergedVietPhrase` (cùng hàng với mọi lượt ghi từ điển gốc khác).
///
/// Các bước, bước nào lỗi cũng khôi phục cả hai file về như trước khi bấm:
/// 1. Sao lưu `VietPhrase.dat` ⇒ `VietPhrase.dat.bak-merge`, `CustomVietPhrase.txt` ⇒ `CustomVietPhrase.txt.bak-merge`
///    (giữ lại sau khi xong, lượt sau ghi đè).
/// 2. Dựng `.dat` mới vào **file tạm** — `.dat` đang dùng còn nguyên nếu dựng lỗi (đường cũ `importDictionary` xoá file
///    thật trước rồi mới dựng).
/// 3. Nạp thử file tạm, số từ phải đúng bằng số dòng của file gộp (`expectedCount`, từ meta của lượt gộp).
/// 4. Thay file thật bằng file tạm, ghi lớp sửa đổi rỗng.
/// 5. Nạp lại từ điển, số từ VietPhrase đã nạp phải khớp bước 3.
enum DictionaryMergeImporter {
    static let customBackupFileName = "CustomVietPhrase.txt.bak-merge"

    enum ImportError: LocalizedError {
        /// Số từ của bản mới không khớp file gộp.
        case countMismatch(expected: Int, actual: Int)
        /// Bản mới không đọc được (file dựng hỏng / rỗng).
        case unreadable
        /// Đã khôi phục bản cũ sau khi một bước lỗi.
        case rolledBack(reason: String)
        /// Khôi phục cũng lỗi — bản sao lưu vẫn nằm trong thư mục `translate/`.
        case rollbackFailed(reason: String, rollbackReason: String)

        var errorDescription: String? {
            switch self {
            case .countMismatch(let expected, let actual):
                return "Bản mới có \(actual) từ, file gộp có \(expected) từ."
            case .unreadable:
                return "Không đọc được VietPhrase vừa dựng."
            case .rolledBack(let reason):
                return "Nhập lỗi, đã khôi phục VietPhrase cũ: \(reason)"
            case .rollbackFailed(let reason, let rollbackReason):
                return "Nhập lỗi (\(reason)) và khôi phục cũng lỗi (\(rollbackReason)). Bản sao lưu còn ở thư mục translate."
            }
        }
    }

    /// Trả số từ của VietPhrase mới. `expectedCount == nil` (file gộp của bản app cũ, không có meta) ⇒ chỉ đòi bản mới đọc
    /// được và có từ. `progress` 0…1.
    static func apply(
        mergedFile url: URL,
        expectedCount: Int?,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> Int {
        let manager = TranslationManager.shared
        let root = manager.translateDirectory
        let fileManager = FileManager.default
        let dat = root.appendingPathComponent("VietPhrase.dat")
        let datBackup = root.appendingPathComponent(DictionaryMergeService.backupFileName)
        let custom = manager.customTextURL(isName: false, bookId: nil)
        let customBackup = root.appendingPathComponent(customBackupFileName)
        let temporary = root.appendingPathComponent("VietPhrase.dat.importing-merge")

        // 1. Sao lưu — lỗi ở đây chưa đụng gì tới file thật ⇒ báo lỗi thẳng.
        let hadDat = fileManager.fileExists(atPath: dat.path)
        let hadCustom = fileManager.fileExists(atPath: custom.path)
        if hadDat { try copyReplacing(dat, to: datBackup) }
        if hadCustom { try copyReplacing(custom, to: customBackup) }
        progress(0.1)

        let wordCount: Int
        do {
            // 2–3. Dựng vào file tạm ngoài main, nạp thử.
            wordCount = try await Task.detached(priority: .userInitiated) { () throws -> Int in
                try? FileManager.default.removeItem(at: temporary)
                try DoubleArrayTrieBuilder().build(fromTxtFile: url, toDatFile: temporary)
                let trie = DoubleArrayTrie()
                try trie.load(from: temporary)
                guard trie.isLoaded, trie.wordCount > 0 else { throw ImportError.unreadable }
                return trie.wordCount
            }.value
            if let expectedCount, wordCount != expectedCount {
                throw ImportError.countMismatch(expected: expectedCount, actual: wordCount)
            }
            progress(0.6)

            // 4. Thay file thật, xoá lớp sửa đổi.
            try install(temporary, at: dat)
            try DictionaryTextFileStore.persist(records: [], to: custom)
            progress(0.75)

            // 5. Nạp lại, kiểm bản đã nạp.
            try await manager.loadAllDictionaries()
            let loaded = manager.vietPhraseDict?.wordCount ?? 0
            guard loaded == wordCount else { throw ImportError.countMismatch(expected: wordCount, actual: loaded) }
        } catch {
            try? fileManager.removeItem(at: temporary)
            let reason = error.localizedDescription
            AppLogger.shared.log("❌ [VPMerge] Nhập file gộp lỗi, khôi phục bản cũ: \(reason)")
            do {
                try restore(hadFile: hadDat, backup: datBackup, to: dat)
                try restore(hadFile: hadCustom, backup: customBackup, to: custom)
            } catch let rollbackError {
                AppLogger.shared.log("❌ [VPMerge] Khôi phục lỗi: \(rollbackError.localizedDescription)")
                try? await manager.loadAllDictionaries()
                manager.notifyDictionariesDidUpdate()
                throw ImportError.rollbackFailed(reason: reason, rollbackReason: rollbackError.localizedDescription)
            }
            try? await manager.loadAllDictionaries()
            manager.notifyDictionariesDidUpdate()
            throw ImportError.rolledBack(reason: reason)
        }

        progress(1)
        manager.notifyDictionariesDidUpdate()
        AppLogger.shared.log("📚 [VPMerge] Đã nhập file gộp vào VietPhrase: \(wordCount) từ, xoá lớp sửa đổi Chung")
        return wordCount
    }

    // MARK: - File

    /// Chép `source` sang `destination`, đè bản cũ (qua file tạm cùng thư mục rồi `install`).
    private static func copyReplacing(_ source: URL, to destination: URL) throws {
        let temporary = destination.deletingLastPathComponent()
            .appendingPathComponent(destination.lastPathComponent + ".copying")
        try? FileManager.default.removeItem(at: temporary)
        try FileManager.default.copyItem(at: source, to: temporary)
        try install(temporary, at: destination)
    }

    /// Đưa file về như trước: có bản sao lưu ⇒ chép đè; trước đó không có file ⇒ xoá file vừa sinh ra.
    private static func restore(hadFile: Bool, backup: URL, to destination: URL) throws {
        if hadFile {
            try copyReplacing(backup, to: destination)
        } else if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
    }

    /// Đích đã có ⇒ `replaceItemAt` (không xoá đích trước); chưa có ⇒ `moveItem`.
    private static func install(_ temporary: URL, at destination: URL) throws {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: destination.path) {
            _ = try fileManager.replaceItemAt(destination, withItemAt: temporary)
        } else {
            try fileManager.moveItem(at: temporary, to: destination)
        }
    }
}
