import Observation
import UIKit

/// Khoá app bằng Face ID và che màn ở trình chuyển app. TTS, nhạc, tải truyện không bị đụng tới: chỉ có một cửa sổ phủ lên.
@MainActor
@Observable
final class AppLockController {
    static let shared = AppLockController()

    private(set) var isLocked = false

    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private var isCovering = false
    @ObservationIgnored private var leftAppAt: Date?
    /// Tự hỏi Face ID một lần cho mỗi lần khoá. Huỷ hộp Face ID cũng làm app active lại, không có cờ này là hỏi mãi.
    @ObservationIgnored private var promptsWhenActive = false
    @ObservationIgnored private var window: AppLockWindow?

    private init() {}

    /// `AppLaunchRootView` gọi lúc hiện.
    func start() {
        guard !isStarted else { return }
        isStarted = true
        observe(UIApplication.willResignActiveNotification) { $0.handleWillResignActive() }
        observe(UIApplication.didEnterBackgroundNotification) { $0.handleDidEnterBackground() }
        observe(UIApplication.willEnterForegroundNotification) { $0.handleWillEnterForeground() }
        observe(UIApplication.didBecomeActiveNotification) { $0.handleDidBecomeActive() }
        observe(UIScene.didActivateNotification) { $0.refreshWindow() }
        guard AppLockSettings.locksApp else { return }
        lock(reason: "mở app")
        if UIApplication.shared.applicationState == .active { promptIfNeeded() }
    }

    /// Nút "Mở khoá" và lượt hỏi tự động.
    func requestUnlock() {
        guard isLocked, !AppLockAuthenticator.shared.isAuthenticating else { return }
        promptsWhenActive = false
        Task {
            let outcome = await AppLockAuthenticator.shared.authenticate(reason: "Mở khoá Tàng Công Các")
            // Máy đã gỡ mật mã thì không còn cách nào xác thực: mở, kẻo mất lối vào app.
            guard outcome != .denied else { return }
            isLocked = false
            AppLogger.shared.log("🔒 [AppLock] Đã mở khoá")
            refreshWindow()
        }
    }

    // MARK: - Vòng đời app

    private func handleWillResignActive() {
        guard !AppLockAuthenticator.shared.isAuthenticating, AppLockSettings.coversSwitcher else { return }
        isCovering = true
        refreshWindow()
    }

    private func handleDidEnterBackground() {
        leftAppAt = Date()
        if isLocked {
            promptsWhenActive = true
        } else if AppLockSettings.locksApp, AppLockSettings.relockDelay == 0 {
            lock(reason: "rời app")
        }
    }

    private func handleWillEnterForeground() {
        defer { leftAppAt = nil }
        guard !isLocked, AppLockSettings.locksApp, let leftAppAt else { return }
        let away = Date().timeIntervalSince(leftAppAt)
        // Âm = đồng hồ máy bị chỉnh lùi ⇒ khoá cho chắc.
        if away < 0 || away >= AppLockSettings.relockDelay { lock(reason: "rời app quá lâu") }
    }

    private func handleDidBecomeActive() {
        isCovering = false
        refreshWindow()
        promptIfNeeded()
    }

    private func promptIfNeeded() {
        guard isLocked, promptsWhenActive else { return }
        requestUnlock()
    }

    private func lock(reason: String) {
        AppLogger.shared.log("🔒 [AppLock] Khoá: \(reason)")
        isLocked = true
        promptsWhenActive = true
        refreshWindow()
    }

    // MARK: - Cửa sổ

    private func refreshWindow() {
        guard isLocked || isCovering else {
            window?.isHidden = true
            return
        }
        guard let scene = AppMainWindowScene.current() else { return }
        if window == nil {
            let created = AppLockWindow(windowScene: scene)
            created.windowLevel = AppLockWindow.level
            created.rootViewController = AppLockHostingController(rootView: AppLockScreen(controller: self))
            window = created
        }
        if window?.windowScene !== scene { window?.windowScene = scene }
        if isLocked {
            // Bàn phím nằm ở cửa sổ hệ thống phía trên.
            scene.windows.forEach { $0.endEditing(true) }
        }
        window?.isHidden = false
    }

    private func observe(_ name: Notification.Name, _ handler: @escaping @MainActor (AppLockController) -> Void) {
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { handler(AppLockController.shared) }
        }
    }
}
