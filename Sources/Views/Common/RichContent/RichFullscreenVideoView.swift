import SwiftUI

/// Màn toàn màn của video bài diễn đàn / bài báo (1.3.1276, anh Bửu: "Phát video full thì cho giống trình phát video ngang
/// vậy") — dáng trình phát phim khi nằm ngang: hình phủ kín nền đen, điều khiển `RichVideoControls` (⌄ thoát, cụm giữa,
/// thanh tua, Xoay, Thoát toàn màn), cử chỉ `VideoGestureLayer` kiểu toàn màn (chạm ẩn / hiện, chạm đúp ±10 giây, vuốt ngang
/// tua, vuốt dọc độ sáng / âm lượng, nhấn giữ 2×) + `VideoPlayerGestureHUD`. Trình bày bằng `RichFullscreenVideoPresenter`.
///
/// Lúc hiện: ẩn mọi widget nổi (`FloatingWidgetSuppression`) và áp độ sáng phim đã nhớ (`VideoBrightnessKeeper`) như màn
/// xem phim; rời màn trả lại cả hai.
struct RichFullscreenVideoView: View {
    let playback: RichVideoPlayback
    let onClose: () -> Void

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var chrome = RichVideoChromeState()

    /// iPhone: chiều dọc compact ⇔ đang ngang.
    private var isLandscape: Bool { verticalSizeClass == .compact }

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()
            RichVideoSurface(player: playback.player)
                .ignoresSafeArea()
            VideoGestureLayer(verticalMode: .levels, isTouchLocked: false, handlers: gestureHandlers)
                .ignoresSafeArea()
            VideoPlayerGestureHUD(feedback: chrome.feedback)
                .allowsHitTesting(false)
            RichVideoControls(
                playback: playback,
                chrome: chrome,
                isFullscreen: true,
                isLandscape: isLandscape,
                onToggleFullscreen: onClose,
                onRotate: { VideoOrientationLock.rotate(toLandscape: !isLandscape) }
            )
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            FloatingWidgetSuppression.shared.isSuppressed = true
            VideoBrightnessKeeper.shared.activate(chrome)
            chrome.showControls(playback)
        }
        .onDisappear {
            FloatingWidgetSuppression.shared.isSuppressed = false
            VideoBrightnessKeeper.shared.deactivate(chrome)
            chrome.cancelTimers()
            playback.setTemporaryBoost(false)
        }
        .onChange(of: playback.isPlaying) { _, playing in
            if playing { chrome.scheduleAutoHide(playback) } else { chrome.showControls(playback) }
        }
    }

    @MainActor
    private var gestureHandlers: VideoGestureView.Handlers {
        var handlers = VideoGestureView.Handlers()
        handlers.singleTap = { side in chrome.handleSingleTap(side: side, playback) }
        handlers.doubleTap = { side in chrome.handleDoubleTap(side: side, playback) }
        handlers.panBegan = { kind in chrome.handlePanBegan(kind, playback) }
        handlers.panChanged = { kind, value in chrome.handlePanChanged(kind, value: value, playback) }
        handlers.panEnded = { kind, _ in chrome.handlePanEnded(kind, playback) }
        handlers.longPress = { active in chrome.handleLongPress(active, playback) }
        return handlers
    }
}
