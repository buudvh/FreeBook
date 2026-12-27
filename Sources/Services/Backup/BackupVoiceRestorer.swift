import Foundation

/// Khôi phục giọng của `BackupVoiceArchiver`: **gộp**, giọng đã có trên máy (cùng id, hoặc cùng tên file với vtts) giữ nguyên.
/// Archive cũ không có mục này thì bỏ qua. Trả các dòng lỗi cho báo cáo khôi phục.
enum BackupVoiceRestorer {
    static func restore(from directory: URL) async -> [String] {
        var errors: [String] = []
        // Kho giọng Turbo chỉ được gọi trên MainActor; ba loại này chỉ là vài file nhỏ.
        errors += await MainActor.run {
            merge("Nano", from: directory, merge: mergeNano)
                + merge("Turbo", from: directory, merge: mergeTurbo)
                + merge("DongLao", from: directory, merge: mergeDongLao)
        }
        errors += await restoreVtts(from: directory)
        return errors
    }

    @MainActor
    private static func merge(_ label: String, from directory: URL, merge step: (URL) throws -> Int) -> [String] {
        do {
            let added = try step(directory)
            if added > 0 { AppLogger.shared.log("♻️ [Restore] Đã thêm \(added) giọng \(label)") }
            return []
        } catch {
            AppLogger.shared.log("❌ [Restore] Khôi phục giọng \(label) lỗi: \(error.localizedDescription)")
            return ["Giọng \(label): \(error.localizedDescription)"]
        }
    }

    @MainActor
    private static func mergeNano(from directory: URL) throws -> Int {
        let entry = "\(BackupVoiceArchiver.nanoFolder)/\(BackupVoiceArchiver.indexFileName)"
        guard let data = BackupZipArchive.readStaged(entryName: entry, in: directory) else { return 0 }
        let records = try JSONDecoder().decode([VieNeuCustomVoiceStore.Record].self, from: data)
        let store = VieNeuCustomVoiceStore(rootURL: try VieNeuModelStore().rootURL)
        let samples = directory
            .appendingPathComponent(BackupVoiceArchiver.nanoFolder, isDirectory: true)
            .appendingPathComponent(BackupVoiceArchiver.samplesFolderName, isDirectory: true)
        let added = try store.mergeRestored(records, sampleDirectory: samples)
        if added > 0 {
            do {
                try VieNeuTTSService.shared?.refreshVoiceCatalog()
            } catch {
                AppLogger.shared.log("❌ [Restore] Nạp lại danh sách giọng Nano lỗi: \(error.localizedDescription)")
            }
        }
        return added
    }

    @MainActor
    private static func mergeTurbo(from directory: URL) throws -> Int {
        let entry = "\(BackupVoiceArchiver.turboFolder)/\(BackupVoiceArchiver.indexFileName)"
        guard let data = BackupZipArchive.readStaged(entryName: entry, in: directory) else { return 0 }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let records = try decoder.decode([VieNeuTurboCustomVoiceStore.Record].self, from: data)
        let repository = VieNeuTurboCustomVoiceRepository.shared
        guard let store = repository.store else { throw CocoaError(.fileWriteUnknown) }
        defer { repository.reload() }
        return try store.mergeRestored(
            records, from: directory.appendingPathComponent(BackupVoiceArchiver.turboFolder, isDirectory: true)
        )
    }

    @MainActor
    private static func mergeDongLao(from directory: URL) throws -> Int {
        let entry = "\(BackupVoiceArchiver.dongLaoFolder)/\(BackupVoiceArchiver.dongLaoIndexFileName)"
        guard let data = BackupZipArchive.readStaged(entryName: entry, in: directory) else { return 0 }
        let records = try JSONDecoder().decode([DongLaoClonedVoiceStore.Record].self, from: data)
        return try DongLaoClonedVoiceStore.mergeRestored(
            records, from: directory.appendingPathComponent(BackupVoiceArchiver.dongLaoFolder, isDirectory: true)
        )
    }

    /// Đi qua đúng đường nhập của người dùng (nạp thử rồi mới nhận) nên file hỏng không thành giọng hỏng.
    private static func restoreVtts(from directory: URL) async -> [String] {
        let folder = directory.appendingPathComponent(BackupVoiceArchiver.vttsFolder, isDirectory: true)
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
        )) ?? []
        var errors: [String] = []
        for file in files where VttsImportedVoiceRepository.isSafeFileName(file.lastPathComponent) {
            let fileName = VttsImportedVoiceRepository.targetFileName(for: file)
            guard !VttsImportedVoiceRepository.fileExists(fileName: fileName) else { continue }
            if case .failure(let error) = await VttsImportedVoiceRepository.shared.importVoice(from: file) {
                errors.append("Giọng \(fileName): \(error.localizedDescription)")
            }
        }
        return errors
    }
}
