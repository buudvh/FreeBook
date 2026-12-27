import SwiftData
import SwiftUI

/// Ba việc của một lượt `ScheduledAutoJobsRunner` (dời từ `MainTabView` ở 1.3.1224). Cửa mở / đóng thuộc policy của từng
/// việc; ở đây chỉ có nhịp hoãn sau khi app mở / quay lại, chốt "app vẫn đang hiện" ngay trước khi bắt tay làm, và toast
/// kết quả — service không được gọi `ToastManager`.
extension ScheduledAutoJobsRunner {
    /// Lượt tự động sao lưu tới các đích đã bật (`DriveAutoBackupPolicy`): hiện đúng một toast cho kết quả.
    func runAutomaticBackupIfDue(container: ModelContainer) async {
        guard DriveAutoBackupPolicy.shouldRun() else {
            // Chưa tới kỳ: chỉ tải tiếp phim, nhạc của lượt trước còn dở.
            await MediaBackupCoordinator.shared.runAutomatic(isDue: false, container: container)
            return
        }
        try? await Task.sleep(nanoseconds: DriveAutoBackupPolicy.startupDelayNanoseconds)
        guard !Task.isCancelled else { return }
        // Hết nhịp hoãn mà app đã vào nền (TTS / phim giữ app sống) ⇒ để lần quay lại app kiểm lại.
        guard isAppInForeground else {
            AppLogger.shared.log("⏰ [AutoJobs] Hoãn tự động sao lưu: app đang ở nền")
            return
        }

        let outcome: BackupCoordinator.AutoDriveBackupOutcome
        switch await BackupCoordinator.shared.runScheduledAutoBackup(container: container) {
        case .unchanged:
            // Không có gì đổi kể từ lượt thành công gần nhất: im lặng như `.notDue`. Phim, nhạc không nằm trong dấu vân tay.
            await MediaBackupCoordinator.shared.runAutomatic(isDue: true, container: container)
            return
        case .ran(let ran):
            outcome = ran
        }
        switch outcome {
        case .skipped(.notDue):
            break
        case .skipped(.driveNotLinked):
            // Tới kỳ mà chưa đăng nhập: im lặng thì lượt tự động không bao giờ chạy mà người dùng
            // không hề biết. Policy đã giới hạn nhịp nhắc (24 giờ) nên không thành toast mỗi lượt kiểm.
            ToastManager.shared.show(message: "Tự động sao lưu đang bật nhưng chưa đăng nhập Google Drive", type: .error)
        case .skipped(.telegramNotConfigured):
            ToastManager.shared.show(message: "Tự động sao lưu đang bật nhưng chưa cấu hình Telegram", type: .error)
        case .completed(_, let size, let driveSent, let telegramSent, let failures, _, _, let pruneIncomplete):
            let destinations = [driveSent ? "Drive" : nil, telegramSent ? "Telegram" : nil]
                .compactMap { $0 }.joined(separator: " và ")
            let failureNote = failures.isEmpty ? "" : " — " + failures.joined(separator: "; ")
            ToastManager.shared.show(
                message: "Đã tự động sao lưu (\(size))" + (destinations.isEmpty ? "" : " tới \(destinations)")
                    + failureNote + outcome.pruneNote,
                type: failures.isEmpty && !pruneIncomplete ? .success : .info
            )
        case .failed(let message):
            ToastManager.shared.show(message: "Tự động sao lưu thất bại: \(message)", type: .error)
        }
        if case .skipped = outcome { return }
        await MediaBackupCoordinator.shared.runAutomatic(isDue: true, container: container)
    }

    /// Lượt **tự động** dọn truyện lâu không đọc (`StaleBookCleanupPolicy`, mặc định tắt); hoãn lâu hơn lượt sao lưu để
    /// bản sao lưu chạy trước khi có gì bị xoá. Toast chỉ hiện khi thật sự xoá được truyện hoặc khi lỗi.
    func runStaleBookCleanupIfDue(container: ModelContainer) async {
        guard StaleBookCleanupPolicy.shouldRun() else { return }
        try? await Task.sleep(nanoseconds: StaleBookCleanupPolicy.startupDelayNanoseconds)
        // Hoãn theo giờ chưa đủ: lượt sao lưu (hoặc khôi phục/tải lên bấm tay) có thể còn chạy quá mốc trên.
        // Chờ nó xong để bản sao lưu chụp trước khi có gì bị xoá — kiểm tra mỗi 2 s, tối đa ~10 phút.
        var busyPolls = 0
        while BackupCoordinator.shared.isBusy, !Task.isCancelled, busyPolls < 300 {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            busyPolls += 1
        }
        guard !Task.isCancelled else { return }
        guard isAppInForeground else {
            AppLogger.shared.log("⏰ [AutoJobs] Hoãn dọn truyện lâu không đọc: app đang ở nền")
            return
        }

        switch await StaleBookCleanupCoordinator.runIfDue(container: container) {
        case .skipped:
            break
        case .deleted(let count):
            ToastManager.shared.show(message: "Đã tự động xoá \(count) truyện lâu không đọc", type: .success)
        case .failed(let message):
            ToastManager.shared.show(message: "Tự động dọn truyện cũ thất bại: \(message)", type: .error)
        }
    }

    /// Lịch tự động dọn dung lượng (1.3.762; mặc định bật, chỉ bìa truyện, mỗi ngày sau 03:00): service tự hoãn ~45 s và
    /// chờ sao lưu / khôi phục xong. Chạy im lặng — kết quả xem ở Cài đặt › Thư Viện › Dung lượng › Tự động dọn.
    func runStorageAutoCleanupIfDue(container: ModelContainer) async {
        _ = await StorageAutoCleanupCoordinator.runIfDue(container: container) { self.isAppInForeground }
    }
}
