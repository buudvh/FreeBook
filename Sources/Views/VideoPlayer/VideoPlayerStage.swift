import SwiftUI

/// Khung phim (dọc 16:9 hoặc toàn màn), xếp lớp từ dưới lên:
/// hình (`VideoPlayerSurfaceView`) hoặc trang nhúng → phụ đề (mềm, hoặc bản dịch phụ đề cứng `VideoHardSubtitleOverlay`) → cử chỉ → trạng thái nạp/lỗi → điều khiển → nút
/// "Bỏ qua" + chip một nút (`seekChip`) → HUD cử chỉ → thông báo tự đổi link (`playbackNotice`) → bảng danh sách tập (toàn màn).
///
/// Trang nhúng: phim đang chạy thì như phim thường (`usesAppControlsOnEmbed` — nút của trang bị ẩn, có cử chỉ, phụ đề của
/// app). Đang nạp, quảng cáo, YouTube hoặc người dùng chọn "Dùng nút của trang" ⇒ trang nhận chạm trực tiếp, app chỉ còn
/// thanh trên.
/// Toàn màn: hình, nền và lớp cử chỉ tràn qua vùng an toàn (tai thỏ, home indicator); điều khiển vẫn nằm trong vùng an
/// toàn để không bị che. Hình không tràn khỏi khung nhờ container của `VideoPlayerSurfaceView` tự `clipsToBounds`.
struct VideoPlayerStage: View {
    let session: VideoPlaybackSession
    let controller: VideoPlayerController
    let isLandscape: Bool
    let isFullscreen: Bool
    let onMinimize: () -> Void
    let onClose: () -> Void
    /// Nút "Cửa sổ nhỏ" của thanh trên.
    let onMiniPlayer: () -> Void

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea(.all, edges: bleedEdges)

            let appControls = session.usesAppControlsOnEmbed
            if let embed = session.embedContent {
                VideoEmbedWebView(
                    content: embed,
                    pauseRequest: session.embedPauseRequest,
                    extensionPackageId: session.launch?.extensionPackageId,
                    isMuted: session.isMuted,
                    autoplays: session.embedAutoplays,
                    onMutedByPage: { session.setMuted($0) },
                    session: session,
                    appControls: appControls,
                    hidesPageCaptions: session.hasSubtitles
                )
                .padding(.top, appControls ? 0 : 44)
                .ignoresSafeArea(.all, edges: appControls ? bleedEdges : [])
                if appControls {
                    subtitleOverlay
                    gestureLayer
                }
            } else {
                VideoPlayerSurfaceView(layerView: session.layerView, gravity: controller.gravity.layerGravity)
                    .ignoresSafeArea(.all, edges: bleedEdges)
                // Đang đọc + dịch phụ đề cứng ⇒ phụ đề mềm của tiện ích nhường chỗ (hai lớp chữ chồng nhau khó đọc).
                if !(VideoHardSubtitleEngine.shared.isEnabled && VideoHardSubtitleEngine.shared.isTranslationActive) {
                    subtitleOverlay
                }
                VideoHardSubtitleOverlay(engine: .shared, gravity: controller.gravity)
                    .ignoresSafeArea(.all, edges: bleedEdges)
                gestureLayer
            }

            VideoPlayerStatusView(
                phase: session.phase,
                canTryAnotherServer: session.canTryAnotherServer,
                onRetry: { session.retry() },
                onTryAnotherServer: { session.tryAnotherServer() },
                onOpenErrorLink: { controller.openingErrorLink = $0 }
            )

            VideoPlayerControlsOverlay(
                session: session,
                controller: controller,
                isLandscape: isLandscape,
                isFullscreen: isFullscreen,
                onMinimize: onMinimize,
                onClose: onClose,
                onMiniPlayer: onMiniPlayer
            )

            if !controller.isTouchLocked {
                VideoSkipSegmentButton(session: session, isFullscreen: isFullscreen)
                if let chip = session.seekChip.chip {
                    seekChip(chip)
                }
            }

            VideoPlayerGestureHUD(feedback: controller.feedback)

            if let notice = session.playbackNotice {
                noticeBanner(notice)
            }

            if controller.showsEpisodePanel, isFullscreen {
                VideoEpisodePanel(session: session) {
                    controller.setEpisodePanelVisible(false)
                }
                .transition(.move(edge: .trailing))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: controller.showsEpisodePanel)
        .animation(.easeInOut(duration: 0.25), value: session.playbackNotice)
        .animation(.easeInOut(duration: 0.25), value: session.seekChip.chip)
        .onChange(of: session.usesAppControlsOnEmbed) { _, usesAppControls in
            // Phim nhúng vừa chạy ⇒ hiện nút của app rồi tự ẩn. Trang giành lại nút thì không giữ khoá cảm ứng (nút mở khoá
            // của app che mất thanh trên).
            if !usesAppControls { controller.isTouchLocked = false }
            controller.showControls()
        }
    }

    private var subtitleOverlay: some View {
        VideoSubtitleOverlay(session: session, liftsAboveControls: controller.controlsVisible && !controller.isTouchLocked)
    }

    private var gestureLayer: some View {
        VideoGestureLayer(
            verticalMode: isFullscreen ? .levels : .dismiss,
            isTouchLocked: controller.isTouchLocked,
            handlers: gestureHandlers
        )
        .ignoresSafeArea(.all, edges: bleedEdges)
    }

    private var bleedEdges: Edge.Set { isFullscreen ? .all : [] }

    /// Chip "Đã bỏ qua mở đầu · Xem lại" / "Tiếp tục từ 12:34 · Xem từ đầu" (`session.seekChip`): góc dưới **trái**, cùng
    /// độ cao với nút "Bỏ qua" (góc dưới phải) để không đè nhau và không che thanh tua. Chỉ viên chip nhận chạm.
    private func seekChip(_ chip: MediaSeekChip) -> some View {
        VStack {
            Spacer(minLength: 0)
            HStack {
                MediaSeekChipView(chip: chip, timeText: VideoTimelineRow.format) {
                    session.performSeekChipAction(chip.id)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.leading, 12)
        .padding(.bottom, isFullscreen ? 96 : 84)
        .transition(.opacity)
    }

    /// Nằm dưới thanh trên, không nhận chạm (cả khi đang nhúng trang).
    private func noticeBanner(_ text: String) -> some View {
        VStack {
            Text(text)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.black.opacity(0.75)))
                .padding(.top, 52)
                .padding(.horizontal, 16)
            Spacer(minLength: 0)
        }
        .allowsHitTesting(false)
        .transition(.opacity)
    }

    private var gestureHandlers: VideoGestureView.Handlers {
        let owner = self.controller
        var handlers = VideoGestureView.Handlers()
        handlers.singleTap = { owner.handleSingleTap(side: $0) }
        handlers.doubleTap = { owner.handleDoubleTap(side: $0) }
        handlers.panBegan = { owner.handlePanBegan($0) }
        handlers.panChanged = { owner.handlePanChanged($0, value: $1) }
        handlers.panEnded = { owner.handlePanEnded($0, value: $1) }
        handlers.dismissEnded = { owner.handleDismissEnded(translation: $0, velocity: $1) }
        handlers.longPress = { owner.handleLongPress($0) }
        return handlers
    }
}
