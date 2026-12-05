import Observation
import SwiftData
import UIKit

/// Nhịp kiểm các việc **tự động theo lịch** khi app đang mở (1.3.1224, anh Bửu: "vì sao mấy việc tự động khi đến giờ như
/// sao lưu lại không tự chạy, chỉ khi tôi tắt mở lại máy chạy"): trước đây sao lưu tự động, dọn truyện lâu không đọc và
/// tự động dọn dung lượng chỉ chạy trong `.task` lúc `MainTabView` dựng lần đầu — app để chạy qua giờ hẹn (LiveContainer
/// giữ app sống trong nền) thì không bao giờ tới lượt cho tới khi tắt hẳn app mở lại.
///
/// Một **lượt** = ba việc chạy song song (`+Jobs`; mỗi việc tự hỏi policy của nó, chưa tới kỳ thì về ngay), lượt được gọi:
/// - lúc mở app (`appLaunched`, một lần mỗi tiến trình);
/// - mỗi lần app **quay lại từ nền** (`sceneBecameActive` sau `sceneEnteredBackground` — kéo Trung tâm điều khiển / màn
///   chuyển app chỉ qua `.inactive`, không tính);
/// - mỗi `recheckInterval` (15 phút) khi app **đang hiện trên màn hình** — vào nền là dừng nhịp, không kiểm trong nền để
///   khỏi tranh CPU với TTS / phim đang phát.
///
/// Đang có lượt chạy dở (vd dọn truyện cũ chờ sao lưu xong) ⇒ bỏ lượt mới. Việc nào hết nhịp hoãn mà app đã vào nền thì
/// bỏ lượt đó (lần quay lại app sau kiểm lại); việc đã bắt đầu làm thì để chạy xong. App bị tắt hẳn thì không có gì chạy
/// được (giới hạn của iOS).
///
/// `passToken` tăng ở các lượt quay lại app / theo nhịp (không tăng lúc mở app — `.task` của Kệ đã lo) để Kệ kiểm chương
/// mới tự động lại (`ShelfView` `onChange`; `NewChapterInboxManager.autoCheck` tự xét cửa giãn cách).
@MainActor
@Observable
final class ScheduledAutoJobsRunner {
    static let shared = ScheduledAutoJobsRunner()

    /// Nhịp kiểm lại khi app đang hiện trên màn hình.
    static let recheckInterval: Duration = .seconds(15 * 60)

    /// Tăng mỗi lượt quay lại app / theo nhịp — Kệ đọc để kiểm chương mới.
    private(set) var passToken = 0

    @ObservationIgnored private var hasLaunched = false
    @ObservationIgnored private var didEnterBackground = false
    @ObservationIgnored private var passTask: Task<Void, Never>?
    @ObservationIgnored private var tickerTask: Task<Void, Never>?

    private init() {}

    /// App đang hiện (hoặc chỉ tạm `.inactive`) — chốt chặn trước khi một việc bắt tay làm sau nhịp hoãn.
    var isAppInForeground: Bool {
        UIApplication.shared.applicationState != .background
    }

    /// `.task` của `MainTabView` lúc dựng lần đầu.
    func appLaunched(container: ModelContainer) {
        guard !hasLaunched else { return }
        hasLaunched = true
        runPass(container: container, reason: "mở app")
        startTicker(container: container)
    }

    /// `scenePhase == .active`. Chỉ tính khi trước đó đã vào nền.
    func sceneBecameActive(container: ModelContainer) {
        guard hasLaunched, didEnterBackground else { return }
        didEnterBackground = false
        passToken += 1
        runPass(container: container, reason: "quay lại app")
        startTicker(container: container)
    }

    /// `scenePhase == .background`: dừng nhịp 15 phút (lượt đang chạy dở không bị huỷ).
    func sceneEnteredBackground() {
        didEnterBackground = true
        tickerTask?.cancel()
        tickerTask = nil
    }

    private func startTicker(container: ModelContainer) {
        tickerTask?.cancel()
        tickerTask = Task(priority: .utility) { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: ScheduledAutoJobsRunner.recheckInterval)
                guard !Task.isCancelled, let self, self.isAppInForeground else { return }
                self.passToken += 1
                self.runPass(container: container, reason: "định kỳ 15 phút")
            }
        }
    }

    private func runPass(container: ModelContainer, reason: String) {
        guard passTask == nil else {
            AppLogger.shared.log("⏰ [AutoJobs] Bỏ lượt \(reason): lượt trước còn chạy")
            return
        }
        AppLogger.shared.log("⏰ [AutoJobs] Kiểm việc theo lịch (\(reason))")
        // `.utility`: nén + tải lên + dọn truyện là việc nền, không được tranh CPU với Reader / TTS.
        passTask = Task(priority: .utility) { [weak self] in
            guard let self else { return }
            async let backup: Void = self.runAutomaticBackupIfDue(container: container)
            async let staleBooks: Void = self.runStaleBookCleanupIfDue(container: container)
            async let storage: Void = self.runStorageAutoCleanupIfDue(container: container)
            _ = await (backup, staleBooks, storage)
            self.passTask = nil
        }
    }
}
