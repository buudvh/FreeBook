import Foundation

/// Một thẻ tiến độ của iOS (`BGContinuedProcessingTask`, iOS 26). Thẻ chỉ báo khi bị mất,
/// `SystemProgressCoordinator` quyết định có dừng việc hay không.
@MainActor
final class SystemProgressCard {
    enum Loss {
        /// Người dùng bấm dừng trên thẻ hoặc iOS thu lại — iOS không cho phân biệt.
        case expired
        /// iOS từ chối; `isPermanent` = lần sau cũng vậy (LiveContainer không khai mã tác vụ).
        case refused(reason: String, isPermanent: Bool)
    }

    private enum State {
        case waiting
        case running(NSObject)
        case ended
    }

    private static let totalUnits: Int64 = 10_000
    private static let submitQueue = DispatchQueue(label: "SystemProgressCard.submit", qos: .userInitiated)

    private let identifier: String
    private let onLoss: (SystemProgressCard, Loss) -> Void
    private var state = State.waiting
    private var title: String
    private var subtitle: String
    private var baseUnits: Int64 = 0
    /// Nhích thêm khi chữ đổi mà phần trăm chưa đổi (đang nhận MB của một tập): iOS dừng thẻ đứng yên ~30 giây.
    private var extraUnits: Int64 = 0

    init(title: String, subtitle: String, onLoss: @escaping (SystemProgressCard, Loss) -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.onLoss = onLoss
        // iOS đòi mã bắt đầu bằng bundle id đang chạy (công cụ ký có thể đổi) và mỗi mã chỉ đăng ký một lần.
        identifier = "\(Bundle.main.bundleIdentifier ?? "").progress.\(UUID().uuidString)"
    }

    /// Máy có thẻ và Info.plist đang chạy có khai mã tác vụ.
    static var isAvailable: Bool {
        guard FBContinuedProcessingIsSupported(), let bundleId = Bundle.main.bundleIdentifier else { return false }
        let permitted = Bundle.main.object(forInfoDictionaryKey: "BGTaskSchedulerPermittedIdentifiers") as? [String] ?? []
        return permitted.contains("\(bundleId).progress.*")
    }

    var isRunning: Bool {
        if case .running = state { return true }
        return false
    }

    func submit() {
        let failure = FBContinuedProcessingRegister(identifier, { [weak self] task in
            MainActor.assumeIsolated {
                guard let self else {
                    FBContinuedProcessingComplete(task, true)
                    return
                }
                self.didStart(task)
            }
        }, { [weak self] in
            MainActor.assumeIsolated { self?.didExpire() }
        })
        if let failure {
            state = .ended
            onLoss(self, .refused(reason: failure, isPermanent: true))
            return
        }
        let (identifier, title, subtitle) = (identifier, title, subtitle)
        Self.submitQueue.async { [weak self] in
            var isPermanent = ObjCBool(false)
            guard let reason = FBContinuedProcessingSubmit(identifier, title, subtitle, &isPermanent) else { return }
            let permanent = isPermanent.boolValue
            Task { @MainActor [weak self] in self?.didRefuse(reason: reason, isPermanent: permanent) }
        }
    }

    func update(title: String, subtitle: String, fraction: Double?) {
        let units = Int64(min(1, max(0, fraction ?? 0)) * Double(Self.totalUnits - 1))
        let textChanged = title != self.title || subtitle != self.subtitle
        if units != baseUnits {
            baseUnits = units
            extraUnits = 0
        } else if textChanged {
            extraUnits = min(extraUnits + 1, 50)
        }
        self.title = title
        self.subtitle = subtitle
        guard case .running(let task) = state else { return }
        if textChanged { FBContinuedProcessingSetTitle(task, title, subtitle) }
        showProgress(on: task)
    }

    func finish(success: Bool) {
        switch state {
        case .waiting:
            FBContinuedProcessingCancel(identifier)
        case .running(let task):
            if success { FBContinuedProcessingSetProgress(task, Self.totalUnits, Self.totalUnits) }
            FBContinuedProcessingComplete(task, success)
        case .ended:
            break
        }
        state = .ended
    }

    private func didStart(_ task: NSObject) {
        guard case .waiting = state else {
            // Việc đã xong trước khi iOS kịp mở thẻ.
            FBContinuedProcessingComplete(task, true)
            return
        }
        state = .running(task)
        FBContinuedProcessingSetTitle(task, title, subtitle)
        showProgress(on: task)
    }

    private func didExpire() {
        guard case .running(let task) = state else { return }
        state = .ended
        // Báo trước khi trả lại quyền chạy nền: xong lệnh đó app có thể bị treo ngay.
        onLoss(self, .expired)
        FBContinuedProcessingComplete(task, false)
    }

    private func didRefuse(reason: String, isPermanent: Bool) {
        guard case .waiting = state else { return }
        state = .ended
        onLoss(self, .refused(reason: reason, isPermanent: isPermanent))
    }

    private func showProgress(on task: NSObject) {
        let completed = min(baseUnits + extraUnits, Self.totalUnits - 1)
        FBContinuedProcessingSetProgress(task, completed, Self.totalUnits)
    }
}
