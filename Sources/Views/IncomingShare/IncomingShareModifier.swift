import SwiftData
import SwiftUI

/// Cửa nhận link / file từ app khác, gắn một lần ở `AppLaunchRootView`. `onOpenURL` nằm ở `LegadoLinkImportModifier` (một
/// chỗ nghe duy nhất cho cả app), thứ không phải `legado://` được chuyển sang `IncomingShareCoordinator`.
struct IncomingShareModifier: ViewModifier {
    let container: ModelContainer
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            // LiveContainer đưa link https vào app đang chạy bằng `NSUserActivity`, không qua `onOpenURL`.
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                if let url = activity.webpageURL { IncomingShareCoordinator.shared.receive(url) }
            }
            .onAppear {
                IncomingShareCoordinator.shared.modelContainer = container
                IncomingShareCoordinator.shared.collectPending()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { IncomingShareCoordinator.shared.collectPending() }
            }
    }
}

extension View {
    /// Nhận link / file từ bảng Chia sẻ — xem `IncomingShareModifier`.
    func incomingShareHandler(container: ModelContainer) -> some View {
        modifier(IncomingShareModifier(container: container))
    }
}
