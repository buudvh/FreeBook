import Foundation
import Observation

/// Phần "nút của app cho phim nhúng" của `VideoPlaybackSession`: trang có phim điều khiển được không, người dùng có đang
/// chọn dùng nút của trang không, và đường gửi lệnh xuống WebView đang hiện. Phiên là bên duy nhất ghi (`+Embed`).
@MainActor
@Observable
final class VideoEmbedControl {
    /// Trang đang có phim thật chạy (hoặc đang dừng giữa phim) mà app điều khiển được.
    var isAvailable = false
    /// Hàng "Dùng nút của trang" của ngăn kéo `⋯`: trả nút và cú chạm về cho trang. Giữ qua các tập, tắt khi đóng phim.
    var usesPageControls = false
    /// Cỡ hình của phim, cho nút "Toàn màn" (`VideoPlayerController.toggleFullscreenForVideoShape`).
    @ObservationIgnored var videoSize: CGSize = .zero
    /// Trang này đã phát phim ít nhất một lần ⇒ `currentSeconds` của phiên là giây thật.
    @ObservationIgnored var hasPlayed = false
    /// WebView đang nối. Mở lại màn thì WebView mới có thể nối trước khi WebView cũ gỡ xong ⇒ gỡ phải đúng chủ.
    @ObservationIgnored private var owner: ObjectIdentifier?
    @ObservationIgnored private var run: ((String) -> Void)?

    func connect(_ owner: AnyObject, run: @escaping (String) -> Void) {
        self.owner = ObjectIdentifier(owner)
        self.run = run
    }

    /// `false` ⇒ WebView khác đã nối.
    func disconnect(_ id: ObjectIdentifier) -> Bool {
        guard owner == id else { return false }
        owner = nil
        run = nil
        return true
    }

    func send(_ script: String) {
        run?(script)
    }

    /// Trang mới (đổi tập, đổi server) hoặc trang đã đóng.
    func resetPage() {
        if isAvailable { isAvailable = false }
        hasPlayed = false
        videoSize = .zero
    }
}
