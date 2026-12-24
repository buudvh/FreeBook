import SwiftData
import SwiftUI

/// Báo cho `BrowserDownloadProcessor` biết trình duyệt đang hiện trên màn — gắn một lần vào thân `BypassWebView` bằng
/// `.browserDownloadHandling(onCloseBrowser:)`. Trình duyệt còn hiện thì file tải xong hỏi ngay trên nó; đóng rồi thì file chờ
/// ở hub. Hai sheet mở từ toast (chọn giọng vtts, Sao lưu & khôi phục) nằm ở đây vì phải trình bày trên trình duyệt.
struct BrowserDownloadHandlingModifier: ViewModifier {
    /// Đóng trình duyệt (`dismiss` của `BypassWebView`) — trước khi sang tab Kệ / Tiện ích.
    let onCloseBrowser: () -> Void

    @State private var hostId = UUID()
    @State private var showingBackupHub = false
    @State private var voicePickerEngine: TTSVoiceEngine?

    func body(content: Content) -> some View {
        content
            .onAppear {
                BrowserDownloadProcessor.shared.attach(BrowserDownloadProcessor.Host(
                    id: hostId,
                    close: onCloseBrowser,
                    showVoicePicker: { voicePickerEngine = .vtts },
                    showBackupHub: { showingBackupHub = true }
                ))
            }
            .onDisappear {
                BrowserDownloadProcessor.shared.detach(id: hostId)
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
}

extension View {
    /// Nhập / chia sẻ file mà trình duyệt người dùng tải về (`BrowserDownloadProcessor`).
    func browserDownloadHandling(onCloseBrowser: @escaping () -> Void) -> some View {
        modifier(BrowserDownloadHandlingModifier(onCloseBrowser: onCloseBrowser))
    }
}
