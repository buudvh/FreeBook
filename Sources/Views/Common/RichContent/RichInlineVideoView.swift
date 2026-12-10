import SwiftUI
import UIKit

/// `<video>` trong bài báo / bài diễn đàn **phát tại chỗ** (1.3.1275, anh Bửu: "Sửa video trong diễn đàn cho phép xem tại chỗ
/// luôn, người dùng cần full màn hình thì bấm vào xem"): ô poster + ▶ ⇒ chạm ⇒ phát ngay trong bài. Từ 1.3.1276 (anh Bửu:
/// "Phát video full thì cho giống trình phát video ngang vậy") khung tại chỗ và màn toàn màn dùng chung một bản phát
/// (`RichVideoPlayback`) và lớp điều khiển dáng trình phát phim (`RichVideoControls`) thay `AVPlayerViewController`: chạm
/// khung ẩn / hiện điều khiển, nút ⤢ mở `RichFullscreenVideoPresenter` (phát tiếp, không tải lại). `<audio>` vẫn mở
/// `RichMediaPlayerView` toàn màn.
///
/// - Bản phát chỉ tạo khi bấm (chủ đề dài nhiều video); mỗi lúc **một** video (`RichInlinePlaybackCenter`) — bấm video khác
///   thì video này dừng, về poster. Khung khuất (cuộn xa, rời bài) mà video không ở toàn màn ⇒ dừng hẳn.
/// - Không PiP (đã bỏ từ 1.3.751), không giành màn khoá, không đi phiên phim của app (`VideoPlaybackSession`).
/// - Khung theo tỉ lệ poster (kẹp 4:5 … 2:1; chưa có poster ⇒ 16:9) để bấm ▶ không đổi chiều cao bài.
struct RichInlineVideoView: View {
    let src: String
    let poster: String
    let headers: [String: String]

    @State private var posterImage: UIImage?
    @State private var chrome = RichVideoChromeState()

    /// Poster đã có trong bộ nhớ đệm ⇒ dựng ngay với đúng tỉ lệ (1.3.1282): `LazyVStack` gỡ rồi dựng lại hàng khi cuộn,
    /// trước đây hàng mở ở 16:9 rồi mới nhảy sang tỉ lệ poster ⇒ bài giật giữa lúc cuộn.
    init(src: String, poster: String, headers: [String: String]) {
        self.src = src
        self.poster = poster
        self.headers = headers
        _posterImage = State(initialValue: poster.isEmpty ? nil : RichImageCache.shared.image(for: poster))
    }

    @MainActor
    private var playback: RichVideoPlayback? {
        RichInlinePlaybackCenter.shared.playback(for: src)
    }

    var body: some View {
        ZStack {
            Color.black
            if let playback {
                if playback.isFullscreen {
                    posterLayer
                    Label("Đang phát toàn màn", systemImage: "arrow.up.left.and.arrow.down.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                } else {
                    player(playback)
                }
            } else {
                Button(action: start) {
                    ZStack {
                        posterLayer
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 48))
                            .foregroundColor(.white.opacity(0.9))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Phát video")
            }
        }
        .aspectRatio(Self.aspectRatio(of: posterImage), contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .task(id: poster) { await loadPoster() }
        .onAppear { RichInlinePlaybackCenter.shared.noteInlineAppeared(src: src) }
        .onDisappear {
            chrome.cancelTimers()
            RichInlinePlaybackCenter.shared.noteInlineDisappeared(src: src)
        }
    }

    @ViewBuilder
    private var posterLayer: some View {
        if let posterImage {
            Image(uiImage: posterImage)
                .resizable()
                .scaledToFit()
        }
    }

    @MainActor
    private func player(_ playback: RichVideoPlayback) -> some View {
        ZStack {
            RichVideoSurface(player: playback.player)
            // Lớp chạm SwiftUI riêng: view hình không nhận chạm (`VideoPlayerLayerView`). Chạm trong khung không lọt xuống
            // cử chỉ ẩn / hiện thanh đầu của màn đọc.
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { chrome.toggleControls(playback) }
            RichVideoControls(
                playback: playback,
                chrome: chrome,
                isFullscreen: false,
                isLandscape: false,
                onToggleFullscreen: { RichFullscreenVideoPresenter.present(playback) },
                onRotate: nil
            )
        }
        .onChange(of: playback.isPlaying) { _, playing in
            if playing { chrome.scheduleAutoHide(playback) } else { chrome.showControls(playback) }
        }
        // Điều khiển ẩn hoặc bài đang cuộn ⇒ đóng băng số thời gian (`RichVideoPlayback.inlineTimeFrozen`).
        .onChange(of: chrome.controlsVisible, initial: true) { _, _ in syncTimeFreeze(playback) }
        .onChange(of: RichInlinePlaybackCenter.shared.isHostScrolling) { _, _ in syncTimeFreeze(playback) }
    }

    @MainActor
    private func syncTimeFreeze(_ playback: RichVideoPlayback) {
        playback.setInlineTimeFrozen(!chrome.controlsVisible || RichInlinePlaybackCenter.shared.isHostScrolling)
    }

    @MainActor
    private func start() {
        guard playback == nil, let created = RichVideoPlayback(src: src, headers: headers) else { return }
        RichInlinePlaybackCenter.shared.activate(created)
        created.play()
        chrome.showControls(created)
    }

    @MainActor
    private func loadPoster() async {
        guard !poster.isEmpty else { return }
        if let cached = RichImageCache.shared.image(for: poster) {
            if posterImage !== cached { posterImage = cached }
            return
        }
        posterImage = await RichImageCache.shared.load(url: poster, headers: headers)
    }

    private static func aspectRatio(of image: UIImage?) -> CGFloat {
        guard let size = image?.size, size.width > 0, size.height > 0 else { return 16.0 / 9.0 }
        return min(max(size.width / size.height, 0.8), 2)
    }
}
