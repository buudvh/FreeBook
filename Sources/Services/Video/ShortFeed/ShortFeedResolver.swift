import Foundation

/// Lấy link phát cho một trang feed **không qua trang chi tiết** (hợp đồng "Short video feed"):
/// trang mục lục đầu (`page` nếu có) → `toc` → `chap` của tập đầu **không phải** `section` → `track` của server đầu (nguồn
/// feed có thể chỉ định server đã nhớ — phim ngắn nhiều tập) → `VideoSourceResolver.resolveSource`.
///
/// - Hai bước, mỗi bước một `Task` riêng theo `ShortFeedEntry.id` (nhiều chỗ chờ cùng một trang ⇒ một lượt gọi script):
///   `trackTasks` (mục lục → server → track, chạy JS) và `planTasks` (phân giải track; mỗi trang một `VideoSourceResolver`
///   vì `resolveSource` huỷ lượt trước trên cùng instance). Xong thì giữ kết quả tới khi `forget` / `cancel` / `retain`.
/// - Track `webview` chỉ phân giải (dò media headless / nhúng) khi trang **đang hiện** — không tải trước (hợp đồng);
///   lúc tải trước trả `.awaitsScreen`.
/// - Tải trước gọi script ở chế độ nền (`isInteractive: false`); trang đang hiện mới cho nguồn Legado mở trình duyệt / hỏi
///   mã (`SourceRuntime.userInitiated`).
/// - Script JS không dừng theo `Task.cancel` ⇒ mỗi bước kiểm huỷ sau khi về; chỗ gọi (model) còn tự bỏ kết quả của lượt cũ.
/// - Lỗi ném `Failure` (chữ hiện cho người dùng + link "Mở link lỗi" dựng ngay trong `catch`). Lỗi script / phân giải
///   đã được `ExtensionManager` / `VideoSourceResolver` log ❌ ⇒ ở đây chỉ log ca không có log gốc.
@MainActor
final class ShortFeedResolver {
    enum Outcome {
        case ready(ShortFeedResolvedSource)
        /// Track `webview`: gọi lại với `onScreen: true` khi trang hiện.
        case awaitsScreen
    }

    struct Failure: LocalizedError {
        let message: String
        let link: SourceErrorLink?
        var errorDescription: String? { message }
    }

    /// Một lượt phân giải: trang, ngữ cảnh sách (id, link chi tiết — nguồn Legado dùng), server ưu tiên, trang đang hiện.
    struct Request {
        let entry: ShortFeedEntry
        let bookId: String?
        let bookUrl: String?
        let preferredServerTitle: String?
        let onScreen: Bool
    }

    private struct TrackResult {
        let track: VideoTrack
        let episodeURL: String
        let host: String?
        let localPath: String
    }

    private let packageId: String
    private var trackTasks: [String: Task<TrackResult, Error>] = [:]
    private var planTasks: [String: Task<ShortFeedResolvedSource, Error>] = [:]
    private var resolvers: [String: VideoSourceResolver] = [:]

    init(packageId: String) {
        self.packageId = packageId
    }

    func resolve(_ request: Request) async throws -> Outcome {
        let id = request.entry.id
        let trackTask = trackTasks[id] ?? startTrackTask(request)
        let result = try await trackTask.value
        // Trong lúc chờ, trang có thể đã bị bỏ (`cancel` / `retain`) ⇒ đừng dựng bước phân giải mồ côi cho nó.
        try Task.checkCancellation()
        guard trackTasks[id] == trackTask else { throw CancellationError() }
        if result.track.kind == .webview, !request.onScreen {
            return .awaitsScreen
        }
        let planTask = planTasks[id] ?? startPlanTask(id: id, result: result)
        return .ready(try await planTask.value)
    }

    /// Bỏ kết quả đã giữ của một trang (link hết hạn, thử lại) — lượt `resolve` sau gọi lại từ đầu.
    func forget(_ id: String) {
        cancel(id)
    }

    func cancel(_ id: String) {
        trackTasks.removeValue(forKey: id)?.cancel()
        planTasks.removeValue(forKey: id)?.cancel()
        resolvers.removeValue(forKey: id)?.cancel()
    }

    /// Chỉ giữ việc / kết quả của các trang gần trang đang xem.
    func retain(only ids: Set<String>) {
        let stale = Set(trackTasks.keys).union(planTasks.keys).union(resolvers.keys).subtracting(ids)
        for id in stale { cancel(id) }
    }

    func cancelAll() {
        retain(only: [])
    }

    // MARK: - Bước 1: mục lục → server → track

    private func startTrackTask(_ request: Request) -> Task<TrackResult, Error> {
        let packageId = packageId
        let task = Task<TrackResult, Error> {
            guard let ext = ExtensionLibraryRepository.snapshot(packageId: packageId), !ext.localPath.isEmpty else {
                AppLogger.shared.log("❌ [ShortFeed] Tiện ích \(packageId) chưa cài hoặc đã bị gỡ")
                throw Failure(message: LocalMediaPackage.missingSourceMessage(packageId: packageId, fallback: "Tiện ích nguồn chưa được cài hoặc đã bị gỡ."), link: nil)
            }
            if request.onScreen {
                return try await SourceRuntime.userInitiated { try await Self.fetchTrack(request, ext: ext) }
            }
            return try await Self.fetchTrack(request, ext: ext)
        }
        trackTasks[request.entry.id] = task
        return task
    }

    private static func fetchTrack(_ request: Request, ext: Extension) async throws -> TrackResult {
        let packageId = ext.packageId
        let episodeURL: String
        let episodeHost: String?
        var episodeTitle: String?
        var episodeIndex: Int?
        switch request.entry.target {
        case .item(let detailUrl, let itemHost):
            let tocHost = ExtensionHostResolver.nonEmpty(itemHost) ?? ext.sourceUrl
            let snapshot = ExtensionExecutionSnapshot(
                packageId: packageId, name: ext.name, localPath: ext.localPath, downloadUrl: ext.downloadUrl, configJson: ext.configJson
            )
            let chapters = try await stage("Không lấy được danh sách tập", fallbacks: [detailUrl], host: tocHost) {
                try await BookDetailLoader.shared.fetchFirstPageTOC(
                    snapshot: snapshot, url: detailUrl, host: tocHost, context: context(request, chapterTitle: nil, chapterIndex: nil)
                ).chapters
            }
            guard let first = chapters.enumerated().first(where: { !$0.element.isSection }) else {
                AppLogger.shared.log("❌ [ShortFeed] Mục lục chỉ có dòng section, không có tập để phát")
                throw Failure(message: "Video này không có tập nào để phát.", link: SourceErrorLink.resolve(from: nil, fallback: detailUrl, host: tocHost))
            }
            episodeURL = first.element.url
            episodeHost = ExtensionHostResolver.chapterHost(chapterHost: first.element.host, bookHost: itemHost, packageId: packageId)
            episodeTitle = first.element.name
            episodeIndex = first.offset
        case .episode(let index, let title, let url, let host):
            episodeURL = url
            episodeHost = ExtensionHostResolver.chapterHost(chapterHost: host, bookHost: nil, packageId: packageId)
            episodeTitle = title
            episodeIndex = index
        }
        try Task.checkCancellation()

        let servers = try await stage("Không lấy được danh sách server", fallbacks: [episodeURL], host: episodeHost) {
            try await SourceRuntime.shared.videoServers(
                localPath: ext.localPath, downloadUrl: ext.downloadUrl, url: episodeURL, host: episodeHost,
                configJson: ext.configJson, context: context(request, chapterTitle: episodeTitle, chapterIndex: episodeIndex)
            )
        }
        guard !servers.isEmpty else {
            AppLogger.shared.log("❌ [ShortFeed] Tập đầu không có server phát nào")
            throw Failure(message: "Video này không có server phát nào.", link: SourceErrorLink.resolve(from: nil, fallback: episodeURL, host: episodeHost))
        }
        // Hợp đồng: feed item luôn phát track **đầu**; nguồn feed (phim ngắn nhiều tập) có thể ưu tiên server đã nhớ.
        let server = request.preferredServerTitle.flatMap { title in servers.first { $0.title == title } } ?? servers[0]
        try Task.checkCancellation()

        let track = try await stage("Không lấy được link phát", fallbacks: [episodeURL], host: episodeHost) {
            try await SourceRuntime.shared.videoTrack(
                localPath: ext.localPath, downloadUrl: ext.downloadUrl, data: server.data, configJson: ext.configJson
            )
        }
        try Task.checkCancellation()
        return TrackResult(track: track, episodeURL: episodeURL, host: episodeHost, localPath: ext.localPath)
    }

    private static func context(_ request: Request, chapterTitle: String?, chapterIndex: Int?) -> SourceRuntimeContext {
        SourceRuntimeContext(
            bookId: request.bookId,
            bookUrl: request.bookUrl,
            bookName: ExtensionHostResolver.nonEmpty(request.entry.name),
            bookAuthor: ExtensionHostResolver.nonEmpty(request.entry.author),
            chapterTitle: chapterTitle,
            chapterIndex: chapterIndex,
            isInteractive: request.onScreen
        )
    }

    /// Chạy một bước gọi nguồn; lỗi (trừ huỷ) ⇒ `Failure` với chữ `"<label>: <lỗi>"` và link lỗi dựng ngay tại đây.
    private static func stage<T>(
        _ label: String,
        fallbacks: [String?],
        host: String?,
        _ operation: () async throws -> T
    ) async throws -> T {
        do {
            return try await operation()
        } catch {
            if error is CancellationError || error is Failure { throw error }
            let link = SourceErrorLink.resolve(from: error, fallbacks: fallbacks, host: host)
            throw Failure(message: "\(label): \(error.localizedDescription)", link: link)
        }
    }

    // MARK: - Bước 2: phân giải track

    private func startPlanTask(id: String, result: TrackResult) -> Task<ShortFeedResolvedSource, Error> {
        let resolver = VideoSourceResolver(extensionPackageId: packageId)
        resolvers[id] = resolver
        let task = Task<ShortFeedResolvedSource, Error> {
            do {
                let resolution = try await resolver.resolveSource(result.track, extensionLocalPath: result.localPath)
                try Task.checkCancellation()
                return ShortFeedResolvedSource(resolution: resolution, track: result.track)
            } catch {
                if error is CancellationError { throw error }
                // `VideoSourceResolver` đã log ❌.
                let link = SourceErrorLink.resolve(from: error, fallback: result.episodeURL, host: result.host)
                throw Failure(message: "Không lấy được link phát: \(error.localizedDescription)", link: link)
            }
        }
        planTasks[id] = task
        return task
    }
}
