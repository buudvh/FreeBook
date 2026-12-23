import Foundation

/// Giữ **dòng sao lưu / khôi phục** của màn Thông báo qua lần mở app sau (1.3.1412).
///
/// Anh Bửu 2026-12-23: "giờ ko lưu ram nữa, anh muốn xem được mọi thứ kể cả khi tắt app mở lại" — thay quyết định
/// 2026-10-07 (dòng này chỉ sống trong phiên). Ghi `notification_inbox/backup.json` qua `NotificationInboxStateFile`:
/// - Chỉ ghi lúc **đổi trạng thái** (bắt đầu chạy, đổi giữa sao lưu ↔ khôi phục, xong, lỗi, "Bỏ qua") — nhịp tiến độ
///   không đổi `InboxSnapshot` của lượt đang chạy nên không chạm đĩa.
/// - Mở app mà file còn ghi "đang chạy" ⇒ lượt trước bị cắt vì app tắt ⇒ dựng thành dòng **Thất bại** với lời
///   `NotificationInboxStateFile.interruptedMessage`, chờ "Bỏ qua" như dòng lỗi thường.
///
/// Không dùng `UserDefaults`: `BackupSettingsArchiver` sẽ gói nó vào chính bản sao lưu.
extension BackupCoordinator {
    static let inboxFileName = "backup"

    /// Bản gọn của `progress` đủ để vẽ lại dòng ở màn Thông báo. Lượt **đang chạy** chỉ giữ loại việc (không giữ số /
    /// chi tiết) — nhờ vậy mỗi nhịp tiến độ cho ra cùng một giá trị và `progressDidChange` bỏ qua.
    struct InboxSnapshot: Codable, Equatable {
        enum State: String, Codable {
            case running
            case finished
            case failed
        }

        var state: State
        var isRestore: Bool
        var detail = ""
        var completedUnits = 0
        var totalUnits = 0

        /// `nil` khi `progress` nghỉ (`.idle`) ⇒ không có dòng nào để giữ.
        init?(progress: BackupProgress, isRestore: Bool) {
            switch progress.phase {
            case .idle:
                return nil
            case .finished:
                state = .finished
            case .failed:
                state = .failed
            default:
                state = .running
            }
            self.isRestore = isRestore
            guard state != .running else { return }
            detail = progress.detail
            completedUnits = progress.completedUnits
            totalUnits = progress.totalUnits
        }

        /// Tiến độ dựng lại lúc mở app. Còn "đang chạy" ⇒ lượt đã bị cắt ⇒ thành dòng lỗi.
        var restoredProgress: BackupProgress {
            switch state {
            case .running:
                return BackupProgress(phase: .failed, detail: NotificationInboxStateFile.interruptedMessage)
            case .finished:
                return BackupProgress(phase: .finished, completedUnits: completedUnits, totalUnits: totalUnits, detail: detail)
            case .failed:
                return BackupProgress(phase: .failed, completedUnits: completedUnits, totalUnits: totalUnits, detail: detail)
            }
        }
    }

    /// Gọi từ `didSet` của `progress`.
    func progressDidChange() {
        // Pha xong / lỗi không cho biết lượt là gì (`BackupProgress.isRestore` = `false`) ⇒ giữ loại của pha chạy cuối.
        if progress.isActive {
            progressIsRestore = progress.isRestore
        }
        let snapshot = InboxSnapshot(progress: progress, isRestore: progressIsRestore)
        guard snapshot != savedInboxSnapshot else { return }
        savedInboxSnapshot = snapshot
        if let snapshot {
            NotificationInboxStateFile.save(snapshot, name: Self.inboxFileName)
        } else {
            NotificationInboxStateFile.remove(name: Self.inboxFileName)
        }
    }

    /// Gọi một lần trong `init`: dựng lại dòng của lượt trước (nếu chưa "Bỏ qua").
    func restoreInboxProgress() {
        guard let saved = NotificationInboxStateFile.load(InboxSnapshot.self, name: Self.inboxFileName) else { return }
        // Đặt trước khi gán `progress`: `didSet` so với bản này ⇒ dòng xong / lỗi không bị ghi lại y nguyên; dòng "đang
        // chạy" đổi thành lỗi thì được ghi đè ngay.
        savedInboxSnapshot = saved
        progressIsRestore = saved.isRestore
        progress = saved.restoredProgress
    }
}
