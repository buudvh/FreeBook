import Foundation

extension BackupRestoreWorker {
    func reloadDictionariesIfNeeded(_ dictionaries: BackupDictionaryRestorer.Report) async {
        let touched = dictionaries.customFiles + dictionaries.bookFiles + dictionaries.sharedFiles
        guard touched > 0 else { return }
        do {
            try await TranslationManager.shared.loadAllDictionaries()
        } catch {
            AppLogger.shared.log("⚠️ [Restore] Nạp lại từ điển thất bại: \(error.localizedDescription)")
        }
        // Bước thêm truyện đã tra từ điển riêng (lúc file chưa có) ⇒ bản nhớ rỗng, phải bỏ trước khi tính lại tên.
        TranslationManager.shared.clearBookDictCache()
        TranslationManager.shared.notifyDictionariesDidUpdate()
    }
}
