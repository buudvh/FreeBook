import Foundation

/// Việc dọn dẹp hoãn lại của một màn bị `fullScreenCover` của chính nó che. Bị che thì `onDisappear` nổ mà màn vẫn sống ⇒ không
/// dọn; nhưng màn bị **đóng bằng code** lúc còn bị che thì `onDisappear` không nổ lần nữa. Giữ lease ở `@State` của màn: hiện
/// lại ⇒ `cancel()`; cây view của màn bị gỡ ⇒ `deinit` chạy phần dọn đã hoãn.
///
/// Phần dọn **không** được giữ chính view (view giữ lease ⇒ vòng giữ, không bao giờ giải phóng): chụp từng đối tượng cần dùng.
@MainActor
final class CoveredScreenLease {
    private var cleanUp: (@MainActor () -> Void)?

    var isCovered: Bool { cleanUp != nil }

    func postpone(_ action: @escaping @MainActor () -> Void) {
        cleanUp = action
    }

    func cancel() {
        cleanUp = nil
    }

    deinit {
        guard let cleanUp else { return }
        Task { @MainActor in cleanUp() }
    }
}
