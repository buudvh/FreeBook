import Foundation

/// Xếp chỗ cho file trình duyệt người dùng vừa tải xong (`BrowserDownloadSession.events`) — **một bộ xử lý cho cả app**, sống
/// suốt phiên (1.3.1421; trước đó là modifier của `BypassWebView`, đóng trình duyệt là không còn ai xử lý). Phân loại ở
/// `BrowserDownloadRoute`, từng ngả ở `+Routes`, file chờ ở hub ở `+Held`.
///
/// - **Mỗi lần một file**, theo thứ tự tải xong: file cần người dùng trả lời (bảng chia sẻ, hỏi cài tiện ích / nhập giọng
///   vtts / thêm bản sao lưu) chờ trả lời xong mới tới file kế — hai bảng chia sẻ không đè nhau.
/// - Trình duyệt đang mở (`host`) ⇒ hỏi ngay trên trình duyệt. Đã đóng ⇒ truyện / phim vẫn tự vào Kệ, file cần hỏi nằm ở mục
///   "Cần xem" của sheet hub (`BrowserDownloadHeldStore`), không bật hộp hỏi lên màn đang xem.
/// - Ghi dữ liệu qua service (`LocalFileShelfImporter`, `ExtensionZipImporter`, `VttsImportedVoiceRepository`,
///   `BackupCoordinator`); ở đây chỉ hỏi, hiện toast và điều hướng.
/// - Toast bấm được mở đúng chỗ file vừa vào: Kệ sách / tab Tiện ích (đóng trình duyệt trước), sheet chọn giọng vtts / màn
///   Sao lưu & khôi phục (trên trình duyệt; trình duyệt đã đóng ⇒ sang tab Cài đặt).
@MainActor
final class BrowserDownloadProcessor {
    static let shared = BrowserDownloadProcessor()

    /// Trình duyệt đang hiện trên màn (`BrowserDownloadHandlingModifier` gắn / gỡ).
    struct Host {
        let id: UUID
        let close: () -> Void
        let showVoicePicker: () -> Void
        let showBackupHub: () -> Void
    }

    enum PromptAnswer {
        case confirmed
        case declined
        /// Trình duyệt rời màn khi chưa trả lời, hoặc không tìm được màn để hỏi ⇒ chuyển sang chờ ở hub.
        case unanswered
    }

    private(set) var host: Host?
    let session = BrowserDownloadSession.shared
    let held = BrowserDownloadHeldStore.shared
    /// File app khác gửi vào (`enqueueShared`): không cần trình duyệt đang mở vẫn hỏi được, và không mở bảng chia sẻ ngược lại.
    private var sharedIds: Set<UUID> = []
    /// Lượt đang xử lý là file gửi vào. Mỗi lần chỉ một file nên một cờ là đủ.
    private(set) var isProcessingShared = false
    /// Hỏi được ngay trên màn hiện tại.
    var canPrompt: Bool { host != nil || isProcessingShared }
    private var isRunning = false
    private var promptContinuation: CheckedContinuation<PromptAnswer, Never>?

    /// Trình duyệt đóng hẳn rồi mới đổi tab: lúc màn còn đang trượt xuống, `MainTabView` thấy tab còn bị phủ nên không đưa
    /// tab về trang gốc.
    private static let closeBrowserDelayNanoseconds: UInt64 = 450_000_000

    private init() {}

    // MARK: - Trình duyệt

    func attach(_ newHost: Host) {
        host = newHost
        start()
    }

    func detach(id: UUID) {
        guard host?.id == id else { return }
        host = nil
        // Hộp hỏi / bảng chia sẻ trình bày trên trình duyệt đóng theo nó ⇒ lượt chờ phải xong, kẻo mọi file sau kẹt.
        answerPrompt(.unanswered)
    }

    /// File từ app khác (`IncomingShareCoordinator`), đã nằm trong `BrowserDownloadFiles`: xếp chung hàng với file tải về.
    func enqueueShared(fileURL: URL, fileName: String) {
        let id = UUID()
        sharedIds.insert(id)
        start()
        session.events.send(.finished(id: id, fileURL: fileURL, fileName: fileName))
    }

    /// Nghe từ lần mở trình duyệt đầu tiên hoặc file gửi vào đầu tiên, rồi nghe mãi.
    private func start() {
        guard !isRunning else { return }
        isRunning = true
        Task { @MainActor in
            for await event in session.events.events() {
                if case .finished(let id, _, _) = event { isProcessingShared = sharedIds.remove(id) != nil }
                await process(event)
                isProcessingShared = false
            }
        }
    }

    // MARK: - Chờ trả lời

    /// Chờ bảng chia sẻ / hộp hỏi trên trình duyệt; `answerPrompt` chạy đúng một lần cho mỗi lần chờ.
    func waitForPrompt() async -> PromptAnswer {
        await withCheckedContinuation { promptContinuation = $0 }
    }

    func answerPrompt(_ answer: PromptAnswer) {
        let pending = promptContinuation
        promptContinuation = nil
        pending?.resume(returning: answer)
    }

    // MARK: - Điều hướng của toast

    /// Toast của Kệ / Tiện ích: đóng trình duyệt (nếu còn mở), chờ đóng xong rồi đổi tab.
    func leaveBrowser(then action: @escaping @MainActor () -> Void) {
        guard let host else {
            action()
            return
        }
        host.close()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: Self.closeBrowserDelayNanoseconds)
            action()
        }
    }

    /// Toast của giọng vtts / bản sao lưu: mở sheet ngay trên trình duyệt; trình duyệt đã đóng ⇒ sang tab Cài đặt (nơi có
    /// mục Giọng đọc và Sao lưu & khôi phục).
    func presentOnBrowser(_ present: (Host) -> Void) {
        if let host {
            present(host)
        } else {
            NotificationCenter.default.post(name: NSNotification.Name("navigateToSettingsTab"), object: nil)
        }
    }
}
