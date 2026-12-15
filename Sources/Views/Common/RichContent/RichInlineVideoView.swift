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
/// - Khung **cỡ cố định** (đợt tái cấu trúc ảnh / video): tỉ lệ chốt một lần theo `src` (`RichImageSizeStore.decideVideoAspect`)
///   lúc dựng đầu tiên — cỡ khai trong HTML → cỡ gốc poster đã biết → 16:9 — kẹp 4:5 … 2:1. Poster tải về sau, bấm ▶, ra / vào
///   toàn màn đều không đổi tỉ lệ đã chốt; poster vẽ `.fit` trong khung (dư thì nền đen).
struct RichInlineVideoView: View {
    let src: String
    let poster: String
    let headers: [String: String]

    /// Tỉ lệ khung đã chốt (rộng / cao).
    private let aspectRatio: CGFloat
    @State private var posterImage: UIImage?
    @State private var chrome = RichVideoChromeState()
    /// Giữ khung đang phát đứng yên khi nội dung phía trên đổi cỡ (1.3.1296) — chỉ khi màn khai `richInlineVideoContent()`.
    @State private var anchor = RichInlineVideoAnchor()
    @Environment(\.richInlineVideoAnchoring) private var anchoring

    /// Poster đã có trong bộ nhớ đệm ⇒ dựng ngay với đúng tỉ lệ (1.3.1282): `LazyVStack` gỡ rồi dựng lại hàng khi cuộn,
    /// trước đây hàng mở ở 16:9 rồi mới nhảy sang tỉ lệ poster ⇒ bài giật giữa lúc cuộn.
    init(src: String, poster: String, headers: [String: String], declaredSize: CGSize? = nil) {
        self.src = src
        self.poster = poster
        self.headers = headers
        aspectRatio = RichImageSizeStore.shared.decideVideoAspect(
            src: src, proposed: Self.proposedAspect(declaredSize: declaredSize, poster: poster))
        _posterImage = State(initialValue: poster.isEmpty ? nil
            : RichImageLoader.shared.cachedImage(url: poster, maxPixelWidth: RichImageLoader.columnPixelWidth))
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
        .aspectRatio(aspectRatio, contentMode: .fit)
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
        .richInlineVideoAnchored(anchor, enabled: anchoring)
        .onChange(of: playback.isPlaying) { _, playing in
            if playing { chrome.scheduleAutoHide(playback) } else { chrome.showControls(playback) }
        }
        // Điều khiển ẩn (hoặc bài đang cuộn — center đẩy thẳng) ⇒ đóng băng số thời gian (`RichVideoPlayback.inlineTimeFrozen`).
        .onChange(of: chrome.controlsVisible, initial: true) { _, visible in playback.setInlineControlsVisible(visible) }
    }

    @MainActor
    private func start() {
        guard playback == nil, let created = RichVideoPlayback(src: src, headers: headers) else { return }
        // Mốc cho log `🎞️ [RichVideo]` (1.3.1297): bài nhảy ngay lúc bấm hay về sau.
        AppLogger.shared.log("🎞️ [RichVideo] Bấm ▶ phát tại chỗ (\(URL(string: src)?.host ?? "?"), khung giữ đứng yên: \(anchoring))")
        RichInlinePlaybackCenter.shared.activate(created)
        created.play()
        chrome.showControls(created)
    }

    @MainActor
    private func loadPoster() async {
        guard !poster.isEmpty, posterImage == nil else { return }
        let loaded = await RichImageLoader.shared.image(url: poster, headers: headers,
                                                        maxPixelWidth: RichImageLoader.columnPixelWidth)
        guard !Task.isCancelled, let loaded else { return }
        posterImage = loaded
    }

    /// Tỉ lệ đề xuất khi `src` chưa chốt: cỡ khai trong HTML → cỡ gốc poster đã biết → 16:9; kẹp 4:5 … 2:1.
    private static func proposedAspect(declaredSize: CGSize?, poster: String) -> CGFloat {
        let size = declaredSize ?? (poster.isEmpty ? nil : RichImageSizeStore.shared.naturalSize(for: poster))
        guard let size, size.width > 0, size.height > 0 else { return 16.0 / 9.0 }
        return min(max(size.width / size.height, 0.8), 2)
    }
}
