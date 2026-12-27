import CryptoKit
import Foundation
import SwiftData

/// Hàng đợi tải lên / tải về: một file mỗi lúc, giữ màn hình sáng trong lúc chạy.
extension MediaBackupCoordinator {
    private struct Job {
        let entryId: String
        let ownerId: String
        let part: MediaBackupEntry.Part
        let direction: Direction
        /// Vị trí trong các file cùng hàng của lượt này.
        let index: Int
        let count: Int
    }

    func uploadPending(entryId: String? = nil, container: ModelContainer) {
        start(jobs(.upload, entryId: entryId) { $0.pendingUploads }, container: container)
    }

    func downloadMissing(entryId: String? = nil, part: Int? = nil, container: ModelContainer) {
        start(jobs(.download, entryId: entryId) { entry in
            entry.downloadableParts.filter { part == nil || $0.metadata.part == part }
        }, container: container)
    }

    func cancelTransfers() {
        transferTask?.cancel()
    }

    /// Xoá bản trên Drive, không đụng file trên máy.
    func deleteFromDrive(_ entry: MediaBackupEntry, container: ModelContainer) async {
        guard !isTransferring else {
            notice = Notice(message: "Đang tải file, dừng lại rồi hãy xoá", isError: true)
            return
        }
        let keys = Set(entry.parts.map(\.key))
        do {
            for file in state.remoteFiles where keys.contains(file.metadata.key) {
                try await MediaBackupDriveClient.shared.delete(fileId: file.id)
                state.remoteFiles.removeAll { $0.id == file.id }
            }
            notice = Notice(message: "Đã xoá “\(entry.title)” khỏi Drive", isError: false)
        } catch {
            report(error, doing: "xoá trên Drive")
        }
        state.save()
        await rescan(container: container)
    }

    /// Lượt theo lịch của Tự động sao lưu. `isDue` = lượt sao lưu vừa chạy; lượt trước dở thì chạy tiếp dù chưa tới kỳ.
    func runAutomatic(isDue: Bool, container: ModelContainer) async {
        guard isDue || state.needsContinuation, !isTransferring,
              MediaBackupPreferences.isAutoUploadEnabled, DriveAutoBackupPolicy.isEnabled,
              GoogleDriveTokenStore.hasRefreshToken, MediaBackupKeyStore.load() != nil else { return }
        guard await refresh(container: container) == nil, gate == .ready else { return }
        if pendingCount == 0 {
            setNeedsContinuation(false)
        } else {
            uploadPending(container: container)
        }
    }

    // MARK: - Chạy

    private func jobs(
        _ direction: Direction, entryId: String?, parts: (MediaBackupEntry) -> [MediaBackupEntry.Part]
    ) -> [Job] {
        entries.filter { entryId == nil || $0.id == entryId }.flatMap { entry -> [Job] in
            let selected = parts(entry)
            return selected.enumerated().map { index, part in
                Job(
                    entryId: entry.id, ownerId: entry.ownerId, part: part, direction: direction,
                    index: index, count: selected.count
                )
            }
        }
    }

    private func start(_ jobs: [Job], container: ModelContainer) {
        guard !jobs.isEmpty else { return }
        guard !isTransferring else {
            notice = Notice(message: "Đang tải file khác, đợi xong rồi thử lại", isError: true)
            return
        }
        guard gate == .ready, let key = MediaBackupKeyStore.load()?.key else {
            notice = Notice(message: "Hãy mở màn Phim, nhạc trên Drive để đăng nhập và nhập mật khẩu", isError: true)
            return
        }
        let isUpload = jobs[0].direction == .upload
        if isUpload { setNeedsContinuation(true) }
        let owner = ObjectIdentifier(self)
        ScreenIdleTimerLock.acquire(owner)
        transferTask = Task { [weak self] in
            await self?.run(jobs, key: key)
            guard let self else { return }
            ScreenIdleTimerLock.release(owner)
            self.active = nil
            self.transferTask = nil
            await self.rescan(container: container)
        }
    }

    private func run(_ jobs: [Job], key: SymmetricKey) async {
        var done = 0
        var installedOwners = Set<String>()
        defer { installedOwners.forEach { installed.send($0) } }
        for job in jobs {
            active = ActiveTransfer(
                entryId: job.entryId, direction: job.direction, fraction: Double(job.index) / Double(job.count)
            )
            let transfer = MediaBackupTransfer(masterKey: key) { [weak self] value in
                Task { @MainActor in self?.note(value, job: job) }
            }
            do {
                switch job.direction {
                case .upload:
                    try await upload(job.part.metadata, with: transfer)
                case .download:
                    guard let remote = job.part.remote else { continue }
                    try await transfer.download(remote)
                    installedOwners.insert(job.ownerId)
                }
                done += 1
            } catch is CancellationError {
                if job.direction == .upload { setNeedsContinuation(false) }
                notice = Notice(message: "Đã dừng. Lần sau tải tiếp từ chỗ dở", isError: false)
                return
            } catch {
                report(error, doing: job.direction == .upload ? "tải “\(job.part.metadata.ownerTitle)” lên Drive"
                    : "tải “\(job.part.metadata.ownerTitle)” về máy")
                return
            }
        }
        guard done > 0 else { return }
        if jobs[0].direction == .upload {
            setNeedsContinuation(false)
            notice = Notice(message: "Đã tải \(done) file lên Drive", isError: false)
        } else {
            notice = Notice(message: "Đã tải \(done) file về máy", isError: false)
        }
    }

    private func upload(_ metadata: MediaBackupMetadata, with transfer: MediaBackupTransfer) async throws {
        let key = metadata.key
        let file = try await transfer.upload(metadata, resuming: state.uploadSessions[key]) { [weak self] session in
            await self?.setUploadSession(session, key: key)
        }
        // Bản mới đã nằm trọn trên Drive rồi mới bỏ bản cũ.
        let outdated = state.remoteFiles.filter { $0.metadata.key == key && $0.id != file.id }
        state.remoteFiles.removeAll { $0.metadata.key == key }
        state.remoteFiles.append(file)
        state.save()
        for old in outdated {
            do {
                try await MediaBackupDriveClient.shared.delete(fileId: old.id)
            } catch {
                AppLogger.shared.log("❌ [MediaBackup] Không xoá được bản cũ trên Drive: \(error.localizedDescription)")
            }
        }
    }

    private func setUploadSession(_ session: MediaBackupLocalState.UploadSession?, key: String) {
        state.uploadSessions[key] = session
        state.save()
    }

    private func setNeedsContinuation(_ value: Bool) {
        guard state.needsContinuation != value else { return }
        state.needsContinuation = value
        state.save()
    }

    private func note(_ value: Double, job: Job) {
        guard var current = active, current.entryId == job.entryId, current.direction == job.direction else { return }
        // Chỉ phát khi phần trăm đổi, và không lùi (báo cáo của file trước có thể tới trễ).
        let fraction = (Double(job.index) + min(max(value, 0), 1)) / Double(job.count)
        guard Int(fraction * 100) > Int(current.fraction * 100) else { return }
        current.fraction = fraction
        active = current
    }

    private func report(_ error: Error, doing action: String) {
        AppLogger.shared.log("❌ [MediaBackup] Lỗi khi tải hoặc xoá file: \(error.localizedDescription)")
        notice = Notice(message: "Không \(action) được: \(error.localizedDescription)", isError: true)
    }
}
