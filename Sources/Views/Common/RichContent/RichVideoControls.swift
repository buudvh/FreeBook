import SwiftUI

/// Lớp điều khiển của video bài diễn đàn / bài báo, cùng dáng `VideoPlayerControlsOverlay` của trình phát phim (1.3.1276):
/// nền chuyển màu, cụm giữa lùi 10 giây · phát / dừng · tới 10 giây, thanh dưới = thời gian · thanh tua · còn lại và hàng
/// nút (tắt / bật tiếng … Xoay · Toàn màn / Thoát toàn màn). Toàn màn thêm thanh trên với ⌄ thoát toàn màn.
///
/// Tự ẩn chỉ làm trong suốt + tắt nhận chạm (giữ cây view), vùng trống rơi xuống lớp chạm bên dưới. Hàng thời gian tách
/// struct riêng để chỉ nó vẽ lại theo nhịp 0,5 giây; khung tại chỗ đóng băng số khi ẩn / đang cuộn (`RichVideoPlayback`).
struct RichVideoControls: View {
    let playback: RichVideoPlayback
    let chrome: RichVideoChromeState
    let isFullscreen: Bool
    let isLandscape: Bool
    let onToggleFullscreen: () -> Void
    /// Nút Xoay — chỉ màn toàn màn truyền.
    let onRotate: (() -> Void)?

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.black.opacity(isFullscreen ? 0.6 : 0.3), Color.black.opacity(0.1), Color.black.opacity(0.65)],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                if isFullscreen {
                    topBar
                }
                Spacer(minLength: 0)
                bottomBar
                    .padding(.bottom, isFullscreen ? 8 : 2)
            }

            centerControls
        }
        .opacity(chrome.controlsVisible ? 1 : 0)
        .allowsHitTesting(chrome.controlsVisible)
        .accessibilityHidden(!chrome.controlsVisible)
        .animation(.easeInOut(duration: 0.2), value: chrome.controlsVisible)
    }

    private var topBar: some View {
        HStack(spacing: 6) {
            VideoPlayerIconButton(systemName: "chevron.down", label: "Thoát toàn màn", alignment: .leading) {
                onToggleFullscreen()
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
    }

    private var bottomBar: some View {
        VStack(spacing: 2) {
            Timeline(playback: playback, chrome: chrome, isInline: !isFullscreen)
            HStack(spacing: 6) {
                VideoPlayerIconButton(
                    systemName: playback.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                    label: playback.isMuted ? "Bật tiếng" : "Tắt tiếng",
                    isActive: playback.isMuted
                ) {
                    playback.setMuted(!playback.isMuted)
                    chrome.showControls(playback)
                }
                Spacer(minLength: 0)
                if let onRotate {
                    VideoPlayerIconButton(
                        systemName: isLandscape ? "rectangle.portrait.rotate" : "rectangle.landscape.rotate",
                        label: isLandscape ? "Xoay dọc" : "Xoay ngang"
                    ) {
                        onRotate()
                        chrome.showControls(playback)
                    }
                }
                VideoPlayerIconButton(
                    systemName: isFullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                    label: isFullscreen ? "Thoát toàn màn" : "Toàn màn"
                ) {
                    onToggleFullscreen()
                }
            }
        }
        .padding(.horizontal, 8)
    }

    private var centerControls: some View {
        HStack(spacing: isFullscreen ? 56 : 32) {
            centerButton(systemName: "gobackward.10", size: 24, label: "Lùi 10 giây") {
                playback.seek(by: -10)
                chrome.showControls(playback)
            }
            ZStack {
                if playback.isBuffering {
                    ProgressView()
                        .tint(.white)
                        .controlSize(.large)
                } else {
                    centerButton(
                        systemName: playback.isPlaying ? "pause.fill" : "play.fill",
                        size: 34,
                        label: playback.isPlaying ? "Tạm dừng" : "Phát"
                    ) {
                        playback.togglePlayPause()
                        chrome.showControls(playback)
                    }
                }
            }
            .frame(width: 64, height: 64)
            centerButton(systemName: "goforward.10", size: 24, label: "Tới 10 giây") {
                playback.seek(by: 10)
                chrome.showControls(playback)
            }
        }
    }

    private func centerButton(systemName: String, size: CGFloat, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(Circle().fill(Color.black.opacity(0.35)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// Thời gian đang xem · thanh tua · còn lại (`VideoTimelineRow` của trình phát phim, đọc bản phát này).
    private struct Timeline: View {
        let playback: RichVideoPlayback
        let chrome: RichVideoChromeState
        /// Khung tại chỗ trong bài cuộn ⇒ thanh tua nhường kéo dọc cho cuộn bài (`VideoSeekBar.yieldsVerticalDrag`).
        let isInline: Bool

        var body: some View {
            let duration = playback.durationSeconds
            let shown = chrome.scrubSeconds ?? playback.currentSeconds
            HStack(spacing: 8) {
                Text(VideoTimelineRow.format(shown))
                    .frame(minWidth: 40, alignment: .leading)
                VideoSeekBar(
                    progress: duration > 0 ? shown / duration : 0,
                    buffered: duration > 0 ? playback.bufferedSeconds / duration : 0,
                    isEnabled: duration > 0,
                    onScrubBegan: { chrome.beginScrub(playback) },
                    onScrubChanged: { chrome.updateScrub(fraction: $0, playback) },
                    onScrubEnded: { chrome.endScrub(playback) },
                    yieldsVerticalDrag: isInline
                )
                Text(duration > 0 ? "-" + VideoTimelineRow.format(max(0, duration - shown)) : "--:--")
                    .frame(minWidth: 44, alignment: .trailing)
            }
            .font(.caption.monospacedDigit().weight(.semibold))
            .foregroundStyle(.white)
        }
    }
}
