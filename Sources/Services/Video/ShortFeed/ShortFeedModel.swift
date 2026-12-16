import Foundation
import Observation

/// Model của feed video ngắn dọc (reels): hàng chờ, trang đang xem, trạng thái từng trang, phát / dừng.
///
/// - **Phát** = trang đang xem + người dùng không dừng (`isUserPaused`) + không bị chặn (`blockers`: ra nền / khoá màn,
///   bị màn khác che, ngắt âm thanh) + trình phát đã sẵn sàng. Mọi lối phát lại (`applyPlayback`) đều giành lại phiên âm
///   thanh (`ShortFeedAudioSession.claim`). Trang khác **không bao giờ** phát.
/// - **Cửa sổ**: chỉ trang đang xem, kế, trước có trình phát (`ShortFeedPlayerPool`); kế nữa chỉ phân giải sẵn link.
///   Trang xa hơn bỏ hết (slot, link, việc nạp) — vuốt lại thì nạp lại.
/// - **Thế hệ** theo trang (`generations`): mỗi lượt nạp mang số thế hệ, kết quả về muộn của lượt cũ bị bỏ.
/// - **Không ghi gì** vào thư viện khi vuốt; ghi (nếu có) do `ShortFeedSource` quyết (`noteProgress`, `save`).
/// - Không `deinit` (main actor): màn feed gọi `shutdown()` khi đóng (✕ và `onDisappear` của gốc, gọi lặp an toàn).
///
/// File phụ: `+Events` (sự kiện trình phát: sẵn sàng, hết video, lỗi), `+Prefetch` (tải trước, cửa sổ, tải thêm trang),
/// `+Lifecycle` (ra nền, bị che, ngắt âm thanh, cảnh báo bộ nhớ), `+Actions` (chạm dừng / phát, tắt tiếng, thử lại, lưu).
@MainActor
@Observable
final class ShortFeedModel {
    enum EndAction {
        /// Hết video ⇒ phát lại từ đầu (feed item).
        case loop
        /// Hết video ⇒ cuộn sang trang kế (phim ngắn nhiều tập).
        case advance
    }

    enum PageState {
        /// Chưa nạp / đã bỏ — hiện bìa.
        case idle
        /// Đang lấy link phát (trang đang xem) — bìa + vòng xoay.
        case resolving
        /// Có trình phát; `isReady` = đã có khung đầu (trước đó vẫn bìa + vòng xoay).
        case player(isReady: Bool)
        /// Phương án nhúng trang (`VideoEmbedWebView`, chỉ dựng ở trang đang xem).
        case embed(VideoPlaybackSession.EmbedContent)
        case failed(message: String, link: SourceErrorLink?)
    }

    enum Blocker: Hashable {
        case background
        case covered
        case interruption
    }

    /// Kết quả nút lưu / chạm đúp — View hiện toast rồi đặt `nil`.
    struct SaveNotice: Identifiable {
        let id = UUID()
        let title: String
        let outcome: VideoWatchShelfAdder.Outcome
    }

    // MARK: - Trạng thái cho View (chỉ model ghi)

    var entries: [ShortFeedEntry]
    private(set) var currentId: String?
    var pageStates: [String: PageState] = [:]
    var isUserPaused = false
    var isMuted: Bool
    var isLoadingMore = false
    var savedIds: Set<String> = []
    var savingIds: Set<String> = []
    var saveNotice: SaveNotice?
    /// Trang model muốn View cuộn tới (hết tập ⇒ tập kế); `select` của trang đó xoá.
    var requestedScrollId: String?
    /// Tăng mỗi lần trang nhúng phải dừng (`VideoEmbedWebView.pauseRequest`).
    var embedPauseToken = 0
    private(set) var isClosed = false

    // MARK: - Bên trong

    let source: any ShortFeedSource
    let progress = ShortFeedProgress()
    let initialId: String?
    @ObservationIgnored let pool = ShortFeedPlayerPool()
    @ObservationIgnored let resolver: ShortFeedResolver
    @ObservationIgnored let audioSession = ShortFeedAudioSession()
    @ObservationIgnored var blockers: Set<Blocker> = []
    @ObservationIgnored var sources: [String: ShortFeedResolvedSource] = [:]
    @ObservationIgnored var loadTasks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored var generations: [String: Int] = [:]
    @ObservationIgnored var prefetchFailedIds: Set<String> = []
    @ObservationIgnored var prefetchTask: Task<Void, Never>?
    @ObservationIgnored var loadMoreTask: Task<Void, Never>?
    @ObservationIgnored var observers: [NSObjectProtocol] = []
    @ObservationIgnored var startSeekIds: Set<String> = []
    @ObservationIgnored private var holdsIdleLock = false
    /// Trang nhúng đang xem đã bị yêu cầu dừng (bị che / ra nền) — trang web không tự phát lại khi hết chặn.
    @ObservationIgnored private var embedHeldPaused = false
    @ObservationIgnored private var hasStarted = false
    /// Mở feed ở trạng thái dừng sẵn (mở lại phim ngắn nhiều tập lúc khởi động — `ReaderSessionRestoreStore`).
    @ObservationIgnored var startsPaused = false

    init(source: any ShortFeedSource, entries: [ShortFeedEntry], startId: String) {
        self.source = source
        self.entries = entries
        initialId = entries.contains { $0.id == startId } ? startId : entries.first?.id
        resolver = ShortFeedResolver(packageId: source.packageId)
        isMuted = Self.startsMuted(packageId: source.packageId)
    }

    /// Như `VideoMutePolicy.shouldStartMuted` nhưng theo nguồn (feed không có `Book`).
    static func startsMuted(packageId: String) -> Bool {
        switch VideoMutePolicy.current {
        case .none: return false
        case .all: return true
        case .nsfwOnly: return RepositoryFilterPolicy.isNsfwSource(packageId: packageId)
        }
    }

    /// Màn feed hiện lần đầu: gắn quan sát vòng đời rồi mở mục bắt đầu.
    func start() {
        guard !hasStarted, !isClosed else { return }
        hasStarted = true
        installLifecycleObservers()
        AppLogger.shared.log("🎞️ [ShortFeed] Mở feed \(source.packageId): \(entries.count) video, tắt tiếng=\(isMuted)")
        if let initialId { select(initialId) }
        if startsPaused { isUserPaused = true; applyPlayback() }
    }

    // MARK: - Trang đang xem

    /// Cuộn dừng ở trang mới (`scrollPosition` của View).
    func select(_ id: String?) {
        guard !isClosed, let id, id != currentId, index(of: id) != nil else { return }
        requestedScrollId = nil
        if let old = currentId { leave(old) }
        currentId = id
        isUserPaused = false
        embedHeldPaused = false
        progress.reset()
        trimWindow()
        if case .failed = pageStates[id] { resetPage(id) }
        activateCurrent()
        schedulePrefetch()
        loadMoreIfNeeded()
    }

    private func leave(_ id: String) {
        guard let slot = pool.slot(for: id) else { return }
        if slot.hasStarted, let entry = entry(id) {
            source.noteProgress(entry, seconds: progress.seconds, duration: progress.duration, isFinal: true)
        }
        // Chỉ dừng, không tua về 0: vuốt dở rồi thả về trang cũ thì phát tiếp đúng chỗ.
        slot.setCurrent(false)
    }

    /// Đưa trang đang xem vào trạng thái phát được: dùng slot / link đã có, hoặc phân giải ngay (ưu tiên trang hiện).
    func activateCurrent() {
        guard let id = currentId else { return }
        if let slot = pool.slot(for: id) {
            if !slot.hasStarted, sources[id]?.isExpired() == true {
                AppLogger.shared.log("🎞️ [ShortFeed] Link phát quá hạn khi chưa phát ⇒ phân giải lại")
                resetPage(id)
            } else {
                slot.setCurrent(true)
                pageStates[id] = .player(isReady: slot.isReady)
                applyPlayback()
                return
            }
        } else if let cached = sources[id] {
            if cached.isExpired() {
                resetPage(id)
            } else {
                install(cached, for: id)
                return
            }
        }
        if loadTasks[id] == nil {
            startLoad(id, onScreen: true)
        } else {
            pageStates[id] = .resolving
        }
        applyPlayback()
    }

    // MARK: - Nạp một trang

    func startLoad(_ id: String, onScreen: Bool) {
        guard !isClosed, loadTasks[id] == nil, let entry = entry(id) else { return }
        let generation = bumpGeneration(id)
        if onScreen { pageStates[id] = .resolving }
        let request = source.resolveRequest(for: entry, onScreen: onScreen)
        loadTasks[id] = Task { [weak self] in
            await self?.runLoad(id: id, generation: generation, request: request)
        }
    }

    private func runLoad(id: String, generation: Int, request: ShortFeedResolver.Request) async {
        do {
            let outcome = try await resolver.resolve(request)
            guard isLive(id, generation) else { return }
            loadTasks[id] = nil
            switch outcome {
            case .awaitsScreen:
                // Track `webview`: chỉ dò media / nhúng khi trang hiện.
                pageStates[id] = .idle
                if id == currentId { startLoad(id, onScreen: true) }
            case .ready(let resolved):
                AppLogger.shared.log("🎞️ [ShortFeed] Có link \(request.onScreen ? "trang đang xem" : "tải trước"): \(resolved.diagnostics)")
                install(resolved, for: id)
            }
        } catch {
            guard isLive(id, generation) else { return }
            loadTasks[id] = nil
            resolver.forget(id)
            if error is CancellationError {
                // Mọi lần model tự huỷ đều đổi thế hệ / đóng feed ⇒ huỷ tới đây là từ ngoài (vd phiên trình duyệt của
                // nguồn Legado bị đóng). Trang đang xem cần nút "Thử lại", không thì vòng xoay mãi.
                if id == currentId {
                    AppLogger.shared.log("⚠️ [ShortFeed] Lượt lấy link của trang đang xem bị huỷ từ ngoài")
                    pageStates[id] = .failed(message: "Đã dừng lấy link phát video này.", link: nil)
                } else {
                    pageStates[id] = .idle
                }
                return
            }
            let failure = error as? ShortFeedResolver.Failure
            let message = failure?.message ?? error.localizedDescription
            if request.onScreen {
                AppLogger.shared.log("❌ [ShortFeed] Không phát được \"\(request.entry.name)\": \(message)")
                pageStates[id] = .failed(message: message, link: failure?.link)
            } else if id == currentId {
                // Tải trước lỗi đúng lúc trang thành trang đang xem ⇒ thử lại ở chế độ trang hiện (nguồn được hỏi người dùng).
                startLoad(id, onScreen: true)
            } else {
                prefetchFailedIds.insert(id)
                pageStates[id] = .idle
                AppLogger.shared.log("⚠️ [ShortFeed] Tải trước lỗi, chờ tới lượt xem: \(message)")
            }
        }
    }

    /// Gắn link đã phân giải vào trang: nhúng trang ⇒ trạng thái `.embed`; còn lại ⇒ slot trình phát (nếu trang còn
    /// trong cửa sổ — không thì giữ link, slot dựng khi trang vào lại).
    func install(_ resolved: ShortFeedResolvedSource, for id: String) {
        sources[id] = resolved
        if resolved.isEmbed {
            pool.remove(id)
            if let content = resolved.embedContent {
                pageStates[id] = .embed(content)
            } else {
                AppLogger.shared.log("❌ [ShortFeed] Phương án nhúng trang không có link lẫn HTML")
                pageStates[id] = .failed(message: "Không phát được video này (trang nhúng rỗng).", link: nil)
            }
            if id == currentId { applyPlayback() }
            return
        }
        // Slot mới / nạp lại (ra ngoài cửa sổ, phương án dự phòng) ⇒ tua lại tới giây mở mà nguồn trả lúc này.
        startSeekIds.remove(id)
        let slot: ShortFeedPlayerSlot?
        if let existing = pool.slot(for: id) {
            existing.load(resolved)
            slot = existing
        } else {
            slot = pool.makeSlot(for: id, source: resolved, muted: isMuted, priority: priorityIds()) { [weak self] slot, event in
                self?.handle(event, from: slot)
            }
        }
        guard let slot else {
            pageStates[id] = .idle
            return
        }
        slot.setCurrent(id == currentId)
        pageStates[id] = .player(isReady: slot.isReady)
        if id == currentId { applyPlayback() }
    }

    /// Bỏ mọi thứ đã có của một trang (slot, link, việc đang chạy) ⇒ lượt nạp sau làm lại từ đầu.
    func resetPage(_ id: String) {
        bumpGeneration(id)
        loadTasks.removeValue(forKey: id)?.cancel()
        resolver.forget(id)
        pool.remove(id)
        sources[id] = nil
        prefetchFailedIds.remove(id)
        startSeekIds.remove(id)
        pageStates[id] = .idle
    }

    // MARK: - Phát / dừng

    func shouldPlay(_ id: String) -> Bool {
        !isClosed && id == currentId && !isUserPaused && blockers.isEmpty
    }

    /// Áp trạng thái phát cho trang đang xem (giành phiên âm thanh mỗi lần bắt đầu / tiếp tục phát); trang khác luôn dừng.
    func applyPlayback() {
        guard !isClosed else { return }
        pool.pauseAll(except: currentId)
        guard let id = currentId else {
            updateActivityFlags()
            return
        }
        let wantsPlay = shouldPlay(id)
        if let slot = pool.slot(for: id) {
            if wantsPlay, slot.isReady {
                if !slot.isPlaying { audioSession.claim(muted: isMuted) }
                slot.play()
            } else {
                slot.pause()
            }
        } else if case .embed = pageStates[id] {
            if wantsPlay {
                if !embedHeldPaused { audioSession.claim(muted: isMuted) }
            } else {
                embedPauseToken += 1
                embedHeldPaused = true
            }
        }
        updateActivityFlags()
    }

    /// Cờ "feed đang phát" (TTS dừng không tắt phiên âm thanh) + giữ màn hình sáng — theo trang đang xem.
    func updateActivityFlags() {
        var active = false
        if !isClosed, let id = currentId {
            if let slot = pool.slot(for: id) {
                // Theo ý muốn phát, không theo `timeControlStatus`: hết video → tua về 0 thì player dừng một nhịp, cờ /
                // khoá màn sáng không được nháy tắt mỗi vòng lặp.
                active = slot.isPlaying || (shouldPlay(id) && slot.isReady)
            } else if case .embed = pageStates[id] {
                active = shouldPlay(id) && !embedHeldPaused
            }
        }
        ShortFeedPlaybackFlag.set(active)
        guard active != holdsIdleLock else { return }
        holdsIdleLock = active
        if active {
            ScreenIdleTimerLock.acquire(ObjectIdentifier(self))
        } else {
            ScreenIdleTimerLock.release(ObjectIdentifier(self))
        }
    }

    // MARK: - Đóng

    /// Đóng feed: dừng + gỡ mọi trình phát, huỷ việc nạp, trả phiên âm thanh. Gọi nhiều lần an toàn.
    func shutdown() {
        guard !isClosed else { return }
        if let id = currentId, pool.slot(for: id)?.hasStarted == true, let entry = entry(id) {
            source.noteProgress(entry, seconds: progress.seconds, duration: progress.duration, isFinal: true)
        }
        isClosed = true
        removeLifecycleObservers()
        prefetchTask?.cancel()
        prefetchTask = nil
        loadMoreTask?.cancel()
        loadMoreTask = nil
        for task in loadTasks.values { task.cancel() }
        loadTasks = [:]
        resolver.cancelAll()
        pool.tearDownAll()
        sources = [:]
        embedPauseToken += 1
        updateActivityFlags()
        audioSession.release()
        AppLogger.shared.log("🎞️ [ShortFeed] Đóng feed \(source.packageId)")
    }

    // MARK: - Tra cứu

    func index(of id: String) -> Int? {
        entries.firstIndex { $0.id == id }
    }

    func entry(_ id: String) -> ShortFeedEntry? {
        index(of: id).map { entries[$0] }
    }

    func neighbor(of id: String, offset: Int) -> String? {
        guard let index = index(of: id), entries.indices.contains(index + offset) else { return nil }
        return entries[index + offset].id
    }

    /// Thứ tự giữ trình phát / link: đang xem → kế → trước → kế nữa (pool chỉ lấy `capacity` mục đầu).
    func priorityIds() -> [String] {
        guard let id = currentId, let index = index(of: id) else { return [] }
        var ids = [id]
        for offset in [1, -1, 2] where entries.indices.contains(index + offset) {
            ids.append(entries[index + offset].id)
        }
        return ids
    }

    func isLive(_ id: String, _ generation: Int) -> Bool {
        !isClosed && generations[id] == generation
    }

    @discardableResult
    func bumpGeneration(_ id: String) -> Int {
        let next = (generations[id] ?? 0) + 1
        generations[id] = next
        return next
    }
}
