import SwiftUI

/// Màn xem bị `fullScreenCover` **của chính nó** che (trình duyệt "Mở link lỗi" / "Trình duyệt", Từ điển truyện): `onDisappear`
/// nổ nhưng không phải rời màn. Gỡ màn lúc đó thì phim bị thu nhỏ vào hub, trả khoá xoay, huỷ lượt đang tải; khi quay lại,
/// `open` lại tự `retry()` trước khi kịp chép cookie ⇒ giữ nguyên hết, phần dọn hoãn vào `coverLease`.
extension VideoPlayerScreen {
    var isCoveredByOwnCover: Bool {
        controller.openingErrorLink != nil || openingDetailErrorLink != nil || openingDetailPage != nil
            || controller.showsBookDictionarySheet
    }

    func screenDidDisappear() {
        if isCoveredByOwnCover {
            coverLease.postpone { [controller, watch] in Self.tearDown(controller: controller, watch: watch) }
            return
        }
        Self.tearDown(controller: controller, watch: watch)
        // Màn đã đóng hẳn ⇒ mới mở trang tiếp theo của lối rời màn (một nhịp main sau, khi UIKit xong chuyển cảnh).
        if let action = pendingExitAction {
            pendingExitAction = nil
            DispatchQueue.main.async { action() }
        }
    }

    /// Lối rời màn lúc còn bị che: `onDisappear` không nổ lần nữa ⇒ việc tiếp theo đi cùng phần dọn đã hoãn.
    func postponeExitActionIfCovered(_ action: (() -> Void)?) {
        guard coverLease.isCovered else { return }
        coverLease.postpone { [controller, watch] in
            Self.tearDown(controller: controller, watch: watch)
            action?()
        }
    }

    private static func tearDown(controller: VideoPlayerController, watch: VideoWatchModel?) {
        controller.cancelTimers()
        controller.onMinimizeRelease = nil
        VideoLeaveToHubCoordinator.shared.unregister(controller)
        FloatingWidgetSuppression.shared.isSuppressed = false
        VideoOrientationLock.resetForExit()
        // `resetForExit` vừa bỏ khoá ⇒ đồng bộ nút khoá xoay nếu màn này hiện lại.
        controller.isOrientationLocked = false
        controller.session.detachScreen(controller)
        VideoBrightnessKeeper.shared.deactivate(controller)
        VideoVolumeObserver.shared.deactivate(controller)
        // Màn xem bị đóng bằng code (presenter mở phim khác, về tab…) không qua `leave` ⇒ huỷ lượt tải ở đây, kẻo tải
        // xong muộn lại tự mở phim khi không còn màn.
        watch?.cancel()
        if let watch {
            VideoWatchPresenter.noteCoverScreen(watch, isVisible: false)
            VideoAutoNextCoordinator.shared.noteScreen(watch, isVisible: false)
        }
    }
}
