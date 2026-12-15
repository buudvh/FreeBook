import SwiftData
import SwiftUI

/// Xếp chỗ cho file trình duyệt người dùng vừa tải xong (`BrowserDownloadSession.events`) — gắn một lần vào thân
/// `BypassWebView` bằng `.browserDownloadHandling(store:onCloseBrowser:)`. Phân loại ở `BrowserDownloadRoute`, từng ngả ở
/// `+Routes`.
///
/// - **Mỗi lần một file**, theo thứ tự tải xong: file cần người dùng trả lời (bảng chia sẻ, hỏi cài tiện ích / nhập giọng
///   vtts / thêm bản sao lưu) chờ trả lời xong mới tới file kế — hai bảng chia sẻ không đè nhau, file tạm của bảng trước
///   không mồ côi. Bảng và hộp hỏi trình bày bằng UIKit từ màn trên cùng (`+Prompts`) nên không bao giờ vướng sheet đang
///   mở của trình duyệt (`.sheet` thứ hai không hiện ⇒ hàng chờ kẹt).
/// - Việc nhập chạy trong `Task` riêng: đóng trình duyệt giữa chừng không huỷ lượt nhập đang ghi CSDL (bộ ghi của Kệ không
///   dọn sách tạo dở), file tạm vẫn được xoá khi xong.
/// - Ghi dữ liệu qua service (`LocalFileShelfImporter`, `ExtensionZipImporter`, `VttsImportedVoiceRepository`,
///   `BackupCoordinator`); ở đây chỉ hỏi, hiện toast và điều hướng.
/// - Toast bấm được mở đúng chỗ file vừa vào: Kệ sách / tab Tiện ích (đóng trình duyệt trước), sheet chọn giọng vtts / màn
///   Sao lưu & khôi phục (trên trình duyệt; trình duyệt đã đóng ⇒ sang tab Cài đặt).
struct BrowserDownloadHandlingModifier: ViewModifier {
    let store: BypassBrowserTabStore
    /// Đóng trình duyệt (`dismiss` của `BypassWebView`) — trước khi sang tab Kệ / Tiện ích.
    let onCloseBrowser: () -> Void

    // Không `private`: `+Routes` / `+Prompts` (file khác) dùng chung các trạng thái này.
    @State var showingBackupHub = false
    @State var voicePickerEngine: TTSVoiceEngine?
    @State var prompt = PromptGate()
    @State var presence = Presence()

    /// Trình duyệt đóng hẳn rồi mới đổi tab: lúc màn còn đang trượt xuống, `MainTabView` thấy tab còn bị phủ nên không đưa
    /// tab về trang gốc.
    static let closeBrowserDelayNanoseconds: UInt64 = 450_000_000

    /// Chờ người dùng trả lời bảng chia sẻ / hộp hỏi. `resume` chạy đúng một lần cho mỗi lần chờ (bảng chia sẻ đóng, nút của
    /// hộp hỏi, hoặc trình duyệt rời màn — màn UIKit trình bày trên nó đóng theo); chỉ dùng trên main.
    final class PromptGate {
        private var continuation: CheckedContinuation<Bool, Never>?

        @MainActor
        func wait() async -> Bool {
            resume(false) // lượt chờ cũ (không bao giờ có khi xử lý tuần tự) không được treo mãi
            return await withCheckedContinuation { continuation = $0 }
        }

        func resume(_ value: Bool) {
            let pending = continuation
            continuation = nil
            pending?.resume(returning: value)
        }
    }

    /// Trình duyệt còn trên màn không — toast bấm được mở chỗ đích trên trình duyệt hay ở tab của app.
    final class Presence {
        var isVisible = false
    }

    func body(content: Content) -> some View {
        content
            .task {
                for await event in store.downloads.events.events() {
                    // `Task` riêng: huỷ vòng nghe (trình duyệt đóng) không lan vào lượt nhập đang chạy.
                    let work = Task { @MainActor in await process(event) }
                    await work.value
                }
            }
            .onAppear { presence.isVisible = true }
            .onDisappear {
                presence.isVisible = false
                prompt.resume(false)
            }
            .sheet(isPresented: $showingBackupHub) {
                Group {
                    backupHub
                        .presentationDragIndicator(.visible)
                }
                .appGlassSheet()
            }
            .ttsVoicePickerSheet(engine: $voicePickerEngine)
    }

    /// Màn Sao lưu & khôi phục trong sheet của trình duyệt. Một số chỗ mở trình duyệt (sheet đo trước) không truyền
    /// `modelContainer` xuống ⇒ gắn container của app cho bước khôi phục.
    @ViewBuilder
    private var backupHub: some View {
        if let container = DownloadManager.shared.container {
            NavigationStack { BackupHubView() }
                .modelContainer(container)
        } else {
            NavigationStack { BackupHubView() }
        }
    }

    // MARK: - Điều hướng của toast

    /// Toast của Kệ / Tiện ích: đóng trình duyệt (nếu còn mở), chờ đóng xong rồi đổi tab.
    @MainActor
    func leaveBrowser(then action: @escaping @MainActor () -> Void) {
        guard presence.isVisible else {
            action()
            return
        }
        onCloseBrowser()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: Self.closeBrowserDelayNanoseconds)
            action()
        }
    }

    /// Toast của giọng vtts / bản sao lưu: mở sheet ngay trên trình duyệt; trình duyệt đã đóng ⇒ sang tab Cài đặt (nơi có
    /// mục Giọng đọc và Sao lưu & khôi phục).
    @MainActor
    func presentOnBrowser(_ present: @escaping @MainActor () -> Void) {
        if presence.isVisible {
            present()
        } else {
            NotificationCenter.default.post(name: NSNotification.Name("navigateToSettingsTab"), object: nil)
        }
    }
}

extension View {
    /// Nhập / chia sẻ file mà trình duyệt người dùng tải về (`BypassBrowserTabStore.downloads`).
    func browserDownloadHandling(store: BypassBrowserTabStore, onCloseBrowser: @escaping () -> Void) -> some View {
        modifier(BrowserDownloadHandlingModifier(store: store, onCloseBrowser: onCloseBrowser))
    }
}
