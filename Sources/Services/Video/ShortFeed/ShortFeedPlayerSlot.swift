import AVFoundation
import Foundation

/// Một `AVPlayer` cho **một** trang feed (`ShortFeedPlayerPool` giữ tối đa 3: trước, đang xem, kế).
///
/// Bộ phát riêng, **không** dùng `VideoPlaybackSession` (singleton gắn màn khoá, cửa sổ nhỏ, phát nền): chỉ dùng lại phần
/// tĩnh — `VideoPlaybackSession.assetOptions`, `HLSPlaylistResourceLoader.makeAsset`, `VideoPlayerLayerView`.
/// - `audiovisualBackgroundPlaybackPolicy = .pauses`, không AirPlay: ra nền / khoá màn là dừng (anh Bửu chốt 16/12).
/// - Trang chưa hiện chỉ đệm `prerollBuffer` giây; trang đang xem để AVPlayer tự chọn.
/// - Mỗi item một `ObjectIdentifier`: KVO / thông báo của item cũ về muộn bị bỏ.
/// - `play()` chỉ do model gọi cho trang đang xem — slot không tự phát khi `readyToPlay`.
/// - Không có `deinit` dọn dẹp (main actor): chủ slot phải gọi `tearDown()`.
@MainActor
final class ShortFeedPlayerSlot {
    enum Event {
        case ready
        case playingChanged(Bool)
        case playedToEnd
        /// `isDecoderLimit`: lỗi -11839 (hết bộ giải mã — nhiều `AVPlayerItem` cùng lúc) ⇒ pool hạ còn 2 slot.
        case failed(message: String, isDecoderLimit: Bool)
        case tick(seconds: Double, duration: Double)
    }

    let entryId: String
    let player = AVPlayer()
    /// View hình của slot — `ShortFeedPlayerSurface` chỉ gắn view này vào trang.
    let layerView = VideoPlayerLayerView()
    var onEvent: ((ShortFeedPlayerSlot, Event) -> Void)?

    private(set) var isReady = false
    /// Đã từng phát (link đang dùng có phiên ⇒ không cần phân giải lại khi quá hạn).
    private(set) var hasStarted = false
    private(set) var isCurrent = false

    private var hlsLoader: HLSPlaylistResourceLoader?
    private var itemId: ObjectIdentifier?
    private var statusObservation: NSKeyValueObservation?
    private var sizeObservation: NSKeyValueObservation?
    private var timeControlObservation: NSKeyValueObservation?
    private var notificationTokens: [NSObjectProtocol] = []
    private var timeObserver: Any?
    private var isTornDown = false

    static let prerollBuffer: TimeInterval = 3
    private static let decoderLimitCode = -11839
    /// Video cao/rộng từ tỉ lệ này trở lên ⇒ phủ kín màn dọc (cắt mép); thấp hơn ⇒ vừa khung.
    private static let fillAspectThreshold: CGFloat = 1.6

    /// `nil` khi kế hoạch là nhúng trang (không phát bằng AVPlayer).
    init?(entryId: String, source: ShortFeedResolvedSource, muted: Bool) {
        self.entryId = entryId
        player.allowsExternalPlayback = false
        player.audiovisualBackgroundPlaybackPolicy = .pauses
        player.isMuted = muted
        layerView.playerLayer.player = player
        guard load(source) else { return nil }
        installPlayerObservers()
    }

    // MARK: - Nạp

    /// Thay item theo kế hoạch mới (phương án dự phòng). `false` nếu kế hoạch là nhúng trang.
    @discardableResult
    func load(_ source: ShortFeedResolvedSource) -> Bool {
        let asset: AVURLAsset
        switch source.plan {
        case .native(let url, let headers):
            asset = AVURLAsset(url: url, options: VideoPlaybackSession.assetOptions(headers: headers, mimeType: source.track.mimeType))
            hlsLoader = nil
        case .hlsText(let playlist, let baseURL, let headers, let subPlaylists):
            let made = HLSPlaylistResourceLoader.makeAsset(playlist: playlist, baseURL: baseURL, headers: headers, subPlaylists: subPlaylists)
            asset = made.asset
            hlsLoader = made.loader
        case .embed:
            return false
        }
        detachItem()
        let item = AVPlayerItem(asset: asset)
        item.preferredForwardBufferDuration = isCurrent ? 0 : Self.prerollBuffer
        observe(item)
        isReady = false
        hasStarted = false
        player.replaceCurrentItem(with: item)
        return true
    }

    // MARK: - Điều khiển

    /// Trang thành / thôi là trang đang xem: đổi mức đệm + bật / tắt nhịp thời gian. Thôi ⇒ dừng.
    func setCurrent(_ current: Bool) {
        guard !isTornDown, current != isCurrent else { return }
        isCurrent = current
        player.currentItem?.preferredForwardBufferDuration = current ? 0 : Self.prerollBuffer
        if current {
            addTimeObserver()
        } else {
            removeTimeObserver()
            player.pause()
        }
    }

    func play() {
        guard !isTornDown, isCurrent else { return }
        hasStarted = true
        player.play()
    }

    func pause() {
        guard player.timeControlStatus != .paused || player.rate != 0 else { return }
        player.pause()
    }

    /// Về giây 0 (lặp lại / rời trang). `thenPlay` chỉ phát nếu lúc tua xong slot vẫn là trang đang xem và model vẫn muốn
    /// phát (`shouldResume`) — handler của `seek` không chắc chạy trên main ⇒ nhảy về main actor.
    func rewind(thenPlay: Bool, shouldResume: @escaping @MainActor () -> Bool = { true }) {
        guard !isTornDown else { return }
        player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
            guard finished, thenPlay else { return }
            let owner = self
            Task { @MainActor in
                guard let owner, shouldResume() else { return }
                owner.play()
            }
        }
    }

    /// Tua tới giây đã nhớ trước lần phát đầu (phim ngắn nhiều tập mở lại giữa tập).
    func seek(toSeconds seconds: Double) {
        guard !isTornDown, seconds.isFinite, seconds > 0 else { return }
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func setMuted(_ muted: Bool) {
        player.isMuted = muted
    }

    var isPlaying: Bool { player.timeControlStatus != .paused }

    /// Gỡ hẳn: item → KVO → thông báo → loader HLS (resource loader chỉ giữ delegate yếu, gỡ sau item).
    func tearDown() {
        guard !isTornDown else { return }
        isTornDown = true
        onEvent = nil
        removeTimeObserver()
        player.pause()
        player.replaceCurrentItem(with: nil)
        detachItem()
        timeControlObservation?.invalidate()
        timeControlObservation = nil
        hlsLoader = nil
        layerView.playerLayer.player = nil
    }

    // MARK: - Quan sát

    private func installPlayerObservers() {
        timeControlObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            let owner = self
            Task { @MainActor in owner?.handleTimeControlChange() }
        }
    }

    private func observe(_ item: AVPlayerItem) {
        let id = ObjectIdentifier(item)
        itemId = id
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] _, _ in
            let owner = self
            Task { @MainActor in owner?.handleStatusChange(itemId: id) }
        }
        sizeObservation = item.observe(\.presentationSize, options: [.new]) { [weak self] _, _ in
            let owner = self
            Task { @MainActor in owner?.handlePresentationSize(itemId: id) }
        }
        let center = NotificationCenter.default
        let endToken = center.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.emit(.playedToEnd, itemId: id) }
        }
        let failToken = center.addObserver(forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: .main) { [weak self] note in
            let error = note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
            MainActor.assumeIsolated {
                self?.emitFailure(error, fallback: "Mất kết nối khi đang phát", itemId: id)
            }
        }
        notificationTokens = [endToken, failToken]
    }

    private func detachItem() {
        statusObservation?.invalidate()
        statusObservation = nil
        sizeObservation?.invalidate()
        sizeObservation = nil
        for token in notificationTokens {
            NotificationCenter.default.removeObserver(token)
        }
        notificationTokens = []
        itemId = nil
    }

    private func handleStatusChange(itemId id: ObjectIdentifier) {
        guard id == itemId, let item = player.currentItem else { return }
        switch item.status {
        case .readyToPlay:
            guard !isReady else { return }
            isReady = true
            emit(.ready, itemId: id)
        case .failed:
            emitFailure(item.error, fallback: "Không phát được video", itemId: id)
        default:
            break
        }
    }

    private func handlePresentationSize(itemId id: ObjectIdentifier) {
        guard id == itemId, let size = player.currentItem?.presentationSize, size.width > 0, size.height > 0 else { return }
        let gravity: AVLayerVideoGravity = size.height / size.width >= Self.fillAspectThreshold ? .resizeAspectFill : .resizeAspect
        if layerView.playerLayer.videoGravity != gravity {
            layerView.playerLayer.videoGravity = gravity
        }
    }

    private func handleTimeControlChange() {
        guard !isTornDown else { return }
        onEvent?(self, .playingChanged(isPlaying))
    }

    private func emit(_ event: Event, itemId id: ObjectIdentifier) {
        guard !isTornDown, id == itemId else { return }
        onEvent?(self, event)
    }

    private func emitFailure(_ error: Error?, fallback: String, itemId id: ObjectIdentifier) {
        let nsError = error as NSError?
        let isDecoderLimit = nsError?.code == Self.decoderLimitCode
            || (nsError?.userInfo[NSUnderlyingErrorKey] as? NSError)?.code == Self.decoderLimitCode
        emit(.failed(message: error?.localizedDescription ?? fallback, isDecoderLimit: isDecoderLimit), itemId: id)
    }

    // MARK: - Nhịp thời gian (chỉ trang đang xem)

    private func addTimeObserver() {
        guard timeObserver == nil else { return }
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            let seconds = time.seconds
            MainActor.assumeIsolated { self?.handleTick(seconds: seconds) }
        }
    }

    /// Gỡ khỏi **đúng** player đã gắn (token của player khác ⇒ AVFoundation ném ngoại lệ).
    private func removeTimeObserver() {
        guard let timeObserver else { return }
        player.removeTimeObserver(timeObserver)
        self.timeObserver = nil
    }

    private func handleTick(seconds: Double) {
        guard !isTornDown, isCurrent else { return }
        let duration = player.currentItem?.duration.seconds ?? 0
        onEvent?(self, .tick(seconds: seconds.isFinite ? seconds : 0, duration: duration.isFinite ? duration : 0))
    }
}
