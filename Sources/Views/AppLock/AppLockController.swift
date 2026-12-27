import Observation
import UIKit

/// Khoá app bằng Face ID và che màn ở trình chuyển app. TTS, nhạc, tải truyện không bị đụng tới: chỉ có một cửa sổ phủ lên.
@MainActor
@Observable
final class AppLockController {
    static let shared = AppLockController()

    /// "Khoá cả app" đang khoá.
    private(set) var isAppLocked = false
    /// Rời app lúc đang bật NSFW, có "Giữ NSFW khi rời app". Một lần xác thực mở cả hai khoá.
    private(set) var isNsfwLocked = false
    /// Đã bấm "Thoát NSFW", đang chờ các màn NSFW bên dưới đóng xong.
    private(set) var isExitingNsfw = false

    var isLocked: Bool { isAppLocked || isNsfwLocked }

    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private var isCovering = false
    @ObservationIgnored private var leftAppAt: Date?
    /// Tự hỏi Face ID một lần cho mỗi lần khoá. Huỷ hộp Face ID cũng làm app active lại, không có cờ này là hỏi mãi.
    @ObservationIgnored private var promptsWhenActive = false
    @ObservationIgnored private var window: AppLockWindow?

    /// Đủ cho màn của nguồn NSFW đóng lại, kẻo bỏ màn che là thoáng thấy.
    private static let nsfwExitDelay: Duration = .milliseconds(700)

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
        lockApp(reason: "mở app")
        if UIApplication.shared.applicationState == .active { promptIfNeeded() }
    }

    /// Nút "Mở khoá" và lượt hỏi tự động.
    func requestUnlock() {
        guard isLocked, !isExitingNsfw, !AppLockAuthenticator.shared.isAuthenticating else { return }
        promptsWhenActive = false
        Task {
            let outcome = await AppLockAuthenticator.shared.authenticate(reason: "Mở khoá Tàng Công Các")
            // Máy đã gỡ mật mã thì không còn cách nào xác thực: mở, kẻo mất lối vào app.
            guard outcome != .denied else { return }
            isAppLocked = false
            isNsfwLocked = false
            AppLogger.shared.log("🔒 [AppLock] Đã mở khoá")
            refreshWindow()
        }
    }

    /// Nút "Thoát NSFW": không cần xác thực. "Khoá cả app" cũng đang khoá thì vẫn phải mở khoá đó.
    func exitNsfw() {
        guard isNsfwLocked, !isExitingNsfw, !AppLockAuthenticator.shared.isAuthenticating else { return }
        isExitingNsfw = true
        ShelfNsfwFilterState.shared.resetToHidden(reason: "Thoát NSFW ở màn khoá")
        Task {
            try? await Task.sleep(for: Self.nsfwExitDelay)
            isExitingNsfw = false
            isNsfwLocked = false
            refreshWindow()
            if isAppLocked, UIApplication.shared.applicationState == .active { requestUnlock() }
        }
    }

    // MARK: - Vòng đời app

    private func handleWillResignActive() {
        guard !AppLockAuthenticator.shared.isAuthenticating,
              AppLockSettings.coversSwitcher || AppLockSettings.keepsNsfwOnLeave else { return }
        isCovering = true
        refreshWindow()
    }

    private func handleDidEnterBackground() {
        // Còn khoá NSFW mà rời app lần nữa: giữ mốc cũ, kẻo hạn của "Khoá cả app" bị tính lại từ đầu.
        if !isLocked || leftAppAt == nil { leftAppAt = Date() }
        if isLocked { promptsWhenActive = true }
        if !isNsfwLocked, AppLockSettings.keepsNsfwOnLeave {
            isNsfwLocked = true
            didLock(reason: "rời app lúc đang bật NSFW")
        }
        if !isAppLocked, AppLockSettings.locksApp, AppLockSettings.relockDelay == 0 {
            lockApp(reason: "rời app")
        }
    }

    private func handleWillEnterForeground() {
        guard !isAppLocked, AppLockSettings.locksApp, let leftAppAt else { return }
        let away = Date().timeIntervalSince(leftAppAt)
        // Âm = đồng hồ máy bị chỉnh lùi ⇒ khoá cho chắc.
        if away < 0 || away >= AppLockSettings.relockDelay { lockApp(reason: "rời app quá lâu") }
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

    private func lockApp(reason: String) {
        isAppLocked = true
        didLock(reason: reason)
    }

    private func didLock(reason: String) {
        AppLogger.shared.log("🔒 [AppLock] Khoá: \(reason)")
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
