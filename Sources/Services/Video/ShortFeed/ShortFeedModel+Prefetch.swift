import Foundation

/// Tải trước, cửa sổ trình phát và tải thêm trang của `ShortFeedModel`.
///
/// - Tải trước chạy sau khi cuộn đứng yên `prefetchDelay` (vuốt nhanh qua nhiều trang không gọi script cho từng trang),
///   **tuần tự**: chờ trang đang xem nạp xong, rồi trang kế, rồi trang kế nữa — một lượt script một lúc. Chế độ nền
///   (`onScreen: false`): nguồn Legado không được mở trình duyệt / hỏi mã; track `webview` chờ tới lượt xem.
/// - Còn ≤ `loadMoreThreshold` video phía sau trang đang xem ⇒ gọi `ShortFeedSource.loadMore` (một lượt một lúc).
extension ShortFeedModel {
    static let prefetchDelay: Duration = .milliseconds(250)
    static let loadMoreThreshold = 3

    func schedulePrefetch() {
        prefetchTask?.cancel()
        prefetchTask = Task { [weak self] in
            try? await Task.sleep(for: Self.prefetchDelay)
            guard !Task.isCancelled else { return }
            await self?.runPrefetch()
        }
    }

    private func runPrefetch() async {
        if let current = currentId, let task = loadTasks[current] {
            await task.value
        }
        guard let current = currentId else { return }
        for offset in [1, 2, -1] {
            guard !Task.isCancelled, !isClosed, currentId == current else { return }
            guard let id = neighbor(of: current, offset: offset) else { continue }
            if let cached = sources[id] {
                if cached.isExpired() {
                    resetPage(id)
                } else {
                    ensureSlot(id, cached: cached)
                    continue
                }
            }
            if prefetchFailedIds.contains(id) { continue }
            if case .failed = pageStates[id] { continue }
            startLoad(id, onScreen: false)
            if let task = loadTasks[id] { await task.value }
        }
    }

    /// Link đã có (tải trước từ khi trang còn ngoài cửa sổ) mà chưa có slot ⇒ dựng slot nếu trang đã vào cửa sổ.
    private func ensureSlot(_ id: String, cached: ShortFeedResolvedSource) {
        guard pool.slot(for: id) == nil, !cached.isEmbed else { return }
        guard priorityIds().prefix(pool.capacity).contains(id) else { return }
        install(cached, for: id)
    }

    /// Chỉ giữ trình phát / link / việc nạp của các trang gần trang đang xem (đang xem, kế, trước, kế nữa).
    func trimWindow() {
        let window = priorityIds()
        let keep = Set(window)
        pool.retain(only: Set(window.prefix(pool.capacity)))
        resolver.retain(only: keep)
        for id in Array(loadTasks.keys) where !keep.contains(id) {
            bumpGeneration(id)
            loadTasks.removeValue(forKey: id)?.cancel()
        }
        sources = sources.filter { keep.contains($0.key) }
        syncPageStates(keep: keep)
    }

    /// Trạng thái trang khớp lại pool (slot bị bỏ ⇒ bìa) và cửa sổ (`keep`; trang ngoài ⇒ bìa, trừ trang lỗi).
    func syncPageStates(keep: Set<String>?) {
        for (id, state) in pageStates {
            switch state {
            case .player:
                if pool.slot(for: id) == nil { pageStates[id] = .idle }
            case .resolving, .embed:
                if let keep, !keep.contains(id) { pageStates[id] = .idle }
            case .idle, .failed:
                break
            }
        }
    }

    // MARK: - Tải thêm trang

    func loadMoreIfNeeded() {
        guard !isClosed, !isLoadingMore, source.canLoadMore,
              let current = currentId, let index = index(of: current),
              entries.count - index - 1 <= Self.loadMoreThreshold else { return }
        isLoadingMore = true
        loadMoreTask = Task { [weak self] in
            guard let self else { return }
            let more = await self.source.loadMore()
            guard !self.isClosed, !Task.isCancelled else { return }
            self.isLoadingMore = false
            let known = Set(self.entries.map(\.id))
            var seen = Set<String>()
            let fresh = more.filter { !known.contains($0.id) && seen.insert($0.id).inserted }
            guard !fresh.isEmpty else { return }
            self.entries.append(contentsOf: fresh)
            self.schedulePrefetch()
            self.loadMoreIfNeeded()
        }
    }
}
