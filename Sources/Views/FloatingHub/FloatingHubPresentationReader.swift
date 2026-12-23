import Combine
import Foundation

/// Gộp các nguồn (AI, thông báo, video phát nền, lượt kiểm tra nguồn thu nhỏ) thành **một** snapshot cho nút hub nổi
/// (1.3.524; 1.3.533 bỏ trình duyệt, thêm Video; 1.3.697 thêm Kiểm tra nguồn — `+SourceCheck`; dòng Video ở `+Media`;
/// 1.3.803 bỏ dòng Âm thanh).
///
/// ## Tập dòng cố định
/// `snapshot.items` **luôn** có đủ `FloatingHubItem.Kind.allCases`, đúng thứ tự. Điều kiện từng có/vắng của
/// một mục nay thành `isEnabled` (sáng/xám). Menu nhờ vậy không bao giờ thêm/bớt dòng — xem bất biến "hub
/// không vẽ lại" của plan đợt 2.
///
/// ## Một reader duy nhất
/// `FloatingHubWindowManager` sở hữu đúng **một** instance và tiêm vào container.
///
/// ## Hai tầng chống vẽ lại
/// - `Snapshot` chỉ phát khi giá trị **thật sự** đổi (`guard updated != snapshot`).
/// - Nút chỉ vẽ lại theo `ButtonState` (tập tiến trình đang chạy + số chưa đọc), **không** theo chữ hay trạng
///   thái phát của dòng. Tiêu đề AI đổi theo từng batch ("Đang quét: Batch N/T") chỉ chạm tới menu, và menu
///   chỉ vẽ khi đang mở.
///
/// ## Không observe cả `AIRuntimeCoordinator`
/// Coordinator ghi `runs` mỗi ≥ 50 ms khi stream. Observe cả object là kéo hub vẽ lại theo nhịp đó (đúng lỗi của
/// view widget AI cũ, xoá ở 1.3.524). Ở đây `runs` được `map` về danh sách nhỏ `AITask` (truyện đang chạy + tác vụ)
/// rồi `removeDuplicates` — chỉ phát khi có truyện bắt đầu/xong hoặc tác vụ đổi chữ (1.3.558). Video cũng vậy: chỉ
/// đọc cầu nối `VideoMiniPlayerState` (`ObservableObject`), không đọc session `@Observable` giữ `AVPlayer`.
///
/// ## Kết quả AI chưa xem (1.3.630)
/// Truyện chạy AI xong trong lúc màn AI của nó đóng vẫn có dòng ở trang "Tác vụ AI" ("Đã xong — bấm để xem") cho tới
/// khi màn AI của truyện được mở. Nó tính là `.ai` trong `runningKinds` (icon ✨, chạm mở trang AI) nhưng **không**
/// nháy: chỉ còn kết quả chưa xem thì `.ai` nằm trong `quietKinds` (người dùng chốt 2026-10-28).
@MainActor
final class FloatingHubPresentationReader: ObservableObject {
    /// Phần trạng thái mà **nút** cần. Cố ý không chứa chữ hay trạng thái phát của dòng.
    struct ButtonState: Equatable {
        /// Các **tiến trình** đang chạy, theo thứ tự `Kind.allCases` (người dùng chốt 2026-10-22): `.ai` khi AI
        /// dùng được, `.video` khi có video thu nhỏ, `.notifications` khi có tác vụ nền (tải/xuất/nhập truyện, sao
        /// lưu, tải model). Tính ở **mọi tab**; tin chưa đọc **không** tính. Số phần tử quyết định icon, nháy và
        /// hành vi chạm của nút hub.
        var runningKinds: [FloatingHubItem.Kind] = []
        /// Mục có trong `runningKinds` nhưng không có gì **đang chạy** — `.ai` / `.sourceCheck` chỉ còn kết quả chưa
        /// xem (1.3.630). Vẫn quyết định icon và hành vi chạm, không làm nút nháy.
        var quietKinds: [FloatingHubItem.Kind] = []
        /// Số chưa đọc — bằng 0 ở tab Kệ Sách hoặc khi không có gì. Chỉ để đọc VoiceOver: nút không đưa tín hiệu
        /// chưa đọc nào lên hình.
        var unreadCount = 0
        /// Có tin ở mục "Cần xem" chưa xử lý (1.3.1410, `+Notices`) ⇒ nút nháy dù không có gì đang chạy.
        var hasNotice = false

        var runningCount: Int { runningKinds.count }
        /// Có ít nhất một tiến trình thật sự đang chạy, hoặc có tin cần xem ⇒ nút nháy đỏ.
        var isPulsing: Bool { hasNotice || runningKinds.contains { !quietKinds.contains($0) } }
    }

    /// Một truyện đang chạy AI, hoặc có kết quả AI chưa xem (1.3.630) — một dòng ở trang "Tác vụ AI" của menu (1.3.558).
    struct AITask: Equatable, Identifiable {
        let bookId: String
        let bookTitle: String
        let taskTitle: String
        let startedAt: Date
        /// `nil` = đang chạy; khác `nil` = đã xong/lỗi, chưa xem.
        var outcome: AIUnseenResult.Outcome? = nil
        var finishedAt: Date? = nil

        var id: String { bookId }
        var isRunning: Bool { outcome == nil }

        /// Dòng phụ của truyện ở trang "Tác vụ AI" (và ở dòng Trợ lý AI khi chỉ có một truyện).
        var detailText: String {
            switch outcome {
            case nil:
                return taskTitle.isEmpty ? "Đang chạy" : taskTitle
            case .finished:
                return "Đã xong — bấm để xem"
            case .failed:
                return "Lỗi — bấm để xem"
            }
        }

        var detailTone: FloatingHubItem.DetailTone {
            switch outcome {
            case nil:
                return .normal
            case .finished:
                return .success
            case .failed:
                return .failure
            }
        }
    }

    struct Snapshot: Equatable {
        /// Luôn đủ `Kind.allCases`, theo thứ tự hiển thị cố định.
        var items: [FloatingHubItem] = FloatingHubItem.Kind.allCases.map { FloatingHubItem(kind: $0) }
        /// Bằng 0 khi mục Thông báo đang xám.
        var unreadCount = 0
        /// Truyện đang chạy AI (bắt đầu gần nhất lên đầu) rồi tới truyện có kết quả chưa xem (xong gần nhất lên đầu) —
        /// trang "Tác vụ AI". Không vào `ButtonState`: tiêu đề tác vụ đổi theo batch không làm vẽ lại nút.
        var aiTasks: [AITask] = []
        /// Lượt kiểm tra nguồn đang thu nhỏ (1.3.697) — trang "Kiểm tra nguồn" khi có hai lượt.
        var sourceChecks: [MinimizedSourceCheck] = []
        /// Tiến trình đang chạy cho nút hub — xem `ButtonState.runningKinds`. Lưu riêng vì "tác vụ nền" không
        /// suy ra được từ `items` (dòng Thông báo gộp cả tin chưa đọc).
        var runningKinds: [FloatingHubItem.Kind] = []
        /// Xem `ButtonState.quietKinds`.
        var quietKinds: [FloatingHubItem.Kind] = []
        /// "N đang chạy" ở đầu sheet (1.3.967): đếm **tác vụ**, không đếm loại dòng — AI đang chạy + tác vụ nền + lượt
        /// kiểm tra nguồn đang chạy + video đang thu nhỏ. Không vào `ButtonState`.
        var runningTaskCount = 0
        /// Xem `ButtonState.hasNotice`.
        var hasNotice = false

        var button: ButtonState {
            ButtonState(runningKinds: runningKinds, quietKinds: quietKinds, unreadCount: unreadCount, hasNotice: hasNotice)
        }
    }

    /// Trạng thái AI lấy từ **giá trị được phát ra** của publisher, không đọc lại property của coordinator.
    private struct AIState: Equatable {
        var tasks: [AITask] = []
        var isFullScreenPresented = false
    }

    /// Trạng thái video nền, cũng lấy từ giá trị được phát ra: `@Published` phát ở willSet nên đọc lại
    /// `VideoMiniPlayerState.shared` ngay trong sink là đọc giá trị **cũ**.
    struct VideoState: Equatable {
        var isActive = false
        var title = ""
        var subtitle = ""
        var isPlaying = false
        var isNsfw = false
    }

    @Published private(set) var snapshot = Snapshot()

    private let inboxReader = NotificationInboxPresenceReader()
    private var aiState = AIState()
    private(set) var videoState = VideoState()
    private var sourceChecks: [MinimizedSourceCheck] = []
    /// Tab Kệ Sách là tab 0 của `MainTabView`; mặc định `true` vì app luôn khởi động ở tab đó. Tab Kệ đã có
    /// nút chuông trên toolbar nên mục Thông báo **xám** ở đó (trước 1.3.533 là vắng hẳn).
    private var isShelfTabActive = true
    /// Công tắc NSFW toàn app — tắt ⇒ bỏ truyện của nguồn NSFW khỏi "Tác vụ AI" (chỉ ẩn, tác vụ vẫn chạy). Dòng Video
    /// **không** lọc: phim NSFW đang phát vẫn hiện để điều khiển / tắt được (tắt NSFW thu phim vào hub, không dừng nó).
    private(set) var includeNsfw = RepositoryFilterPolicy.includesNsfwPreference
    /// Mục "Cần xem" có tin cần nháy — `+Notices` ghi.
    var hasNotice = false
    var cancellables = Set<AnyCancellable>()

    init() {
        let coordinator = AIRuntimeCoordinator.shared
        aiState = AIState(
            tasks: Self.aiTasks(from: coordinator.runs),
            isFullScreenPresented: coordinator.presentedAIBookId != nil
        )
        let video = VideoMiniPlayerState.shared
        videoState = VideoState(
            isActive: video.isActive,
            title: video.title,
            subtitle: video.subtitle,
            isPlaying: video.isPlaying,
            isNsfw: video.isNsfw
        )
        let sourceCheckCoordinator = MinimizedSourceCheckCoordinator.shared
        sourceChecks = sourceCheckCoordinator.entries.filter(\.isMinimized)
        hasNotice = Self.currentHasNotice()
        snapshot = makeSnapshot()
        observeNotices()

        // `@Published` phát ở willSet ⇒ mọi sink đi qua `receive(on:)` rồi mới tính lại. Nhánh AI và Video dùng
        // thẳng giá trị được phát ra (khuôn của window manager widget AI cũ).
        Publishers.CombineLatest(
            coordinator.$runs.map(Self.aiTasks(from:)).removeDuplicates(),
            coordinator.$presentedAIBookId.map { $0 != nil }.removeDuplicates()
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] tasks, isFullScreenPresented in
            guard let self else { return }
            self.aiState = AIState(tasks: tasks, isFullScreenPresented: isFullScreenPresented)
            self.refresh()
        }
        .store(in: &cancellables)

        Publishers.CombineLatest(
            Publishers.CombineLatest4(video.$isActive, video.$title, video.$subtitle, video.$isPlaying),
            video.$isNsfw
        )
            .receive(on: RunLoop.main)
            .sink { [weak self] values, isNsfw in
                guard let self else { return }
                let (isActive, title, subtitle, isPlaying) = values
                self.videoState = VideoState(
                    isActive: isActive,
                    title: title,
                    subtitle: subtitle,
                    isPlaying: isPlaying,
                    isNsfw: isNsfw
                )
                self.refresh()
            }
            .store(in: &cancellables)

        inboxReader.$snapshot
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)

        // Màn kiểm tra đang mở cập nhật tiến độ mỗi giây: chỉ lấy bản **đang thu nhỏ** rồi `removeDuplicates`.
        sourceCheckCoordinator.$entries
            .map { $0.filter(\.isMinimized) }
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] entries in
                guard let self else { return }
                self.sourceChecks = entries
                self.refresh()
            }
            .store(in: &cancellables)

        // Công tắc NSFW là `UserDefaults` (không có publisher riêng): rút về một bit rồi `removeDuplicates`.
        NotificationCenter.default
            .publisher(for: UserDefaults.didChangeNotification)
            .map { _ in RepositoryFilterPolicy.includesNsfwPreference }
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] includeNsfw in
                guard let self, self.includeNsfw != includeNsfw else { return }
                self.includeNsfw = includeNsfw
                self.refresh()
            }
            .store(in: &cancellables)

        // `selectedTab` của `MainTabView` là `@State` cục bộ nên chỉ đọc được qua notification này.
        NotificationCenter.default
            .publisher(for: .appTabDidChange)
            .receive(on: RunLoop.main)
            .sink { [weak self] notification in
                guard let self else { return }
                guard let index = notification.userInfo?[FloatingHubWindowManager.tabIndexUserInfoKey] as? Int else {
                    return
                }
                self.isShelfTabActive = (index == 0)
                self.refresh()
            }
            .store(in: &cancellables)
    }

    func refresh() {
        let updated = makeSnapshot()
        guard updated != snapshot else { return }
        snapshot = updated
    }

    /// Dựng đủ các dòng theo `Kind.allCases` — không nhánh nào được bỏ qua một loại.
    private func makeSnapshot() -> Snapshot {
        let inbox = inboxReader.snapshot
        // Thông báo **luôn** chạm được (mở sheet thông báo) và luôn có chấm đỏ khi còn tin chưa đọc. Ngoại lệ tab Kệ
        // Sách (đã có nút chuông riêng) thực tế chỉ còn đổi số chưa đọc của nút (đuôi nhãn VoiceOver): cờ `isActive`
        // của dòng Thông báo không còn ai đọc, và việc đếm tiến trình bên dưới **không** xét tab.
        let notificationsActive = inbox.shouldShowWidget && !isShelfTabActive
        let unreadCount = notificationsActive ? inbox.unreadCount : 0

        let items = FloatingHubItem.Kind.allCases.map { kind -> FloatingHubItem in
            switch kind {
            case .ai:
                return aiItem()
            case .notifications:
                return FloatingHubItem(
                    kind: .notifications,
                    isEnabled: true,
                    detail: notificationDetail(inbox: inbox),
                    badgeCount: inbox.unreadCount,
                    isActive: notificationsActive
                )
            case .video:
                return videoItem()
            case .sourceCheck:
                return Self.sourceCheckItem(entries: sourceChecks)
            }
        }
        // Tiến trình của nút hub, theo thứ tự `items` (= `Kind.allCases`): AI, Video lấy `isActive` của dòng;
        // Thông báo chỉ tính tác vụ nền, bỏ qua tin chưa đọc và không xét tab.
        let runningKinds = items
            .filter { $0.kind == .notifications ? inbox.hasRunningTask : $0.isActive }
            .map(\.kind)
        // AI / kiểm tra nguồn chỉ còn kết quả chưa xem ⇒ vẫn là mục của nút (icon, chạm) nhưng không nháy.
        let tasks = visibleAITasks
        var quietKinds: [FloatingHubItem.Kind] = []
        if runningKinds.contains(.ai), !tasks.contains(where: \.isRunning) {
            quietKinds.append(.ai)
        }
        if runningKinds.contains(.sourceCheck), !sourceChecks.contains(where: \.isRunning) {
            quietKinds.append(.sourceCheck)
        }
        let runningTaskCount = tasks.filter(\.isRunning).count + inbox.runningCount
            + sourceChecks.filter(\.isRunning).count + (videoState.isActive ? 1 : 0)
        return Snapshot(
            items: items,
            unreadCount: unreadCount,
            aiTasks: tasks,
            sourceChecks: sourceChecks,
            runningKinds: runningKinds,
            quietKinds: quietKinds,
            runningTaskCount: runningTaskCount,
            hasNotice: hasNotice
        )
    }

    private var visibleAITasks: [AITask] {
        includeNsfw ? aiState.tasks : aiState.tasks.filter { !Self.isNsfwBook(bookId: $0.bookId) }
    }

    /// Truyện tự đánh dấu NSFW (`NsfwBookMarkStore`) ⇒ ẩn. Còn lại: `bookId` dựng bởi `BookIdUtils.make` =
    /// `<packageId viết thường>_<16 hex>` ⇒ suy ra nguồn từ tiền tố (run AI không lưu `packageId`). Không khớp tiện ích
    /// đã cài nào (sách nhập file, id kiểu cũ) ⇒ không ẩn.
    private static func isNsfwBook(bookId: String) -> Bool {
        if NsfwBookMarkStore.shared.isMarked(bookId) { return true }
        guard let cut = bookId.lastIndex(of: "_") else { return false }
        let prefix = String(bookId[..<cut])
        guard let ext = ExtensionLibraryRepository.installedSnapshot().first(where: { $0.packageId.lowercased() == prefix }) else {
            return false
        }
        return RepositoryFilterPolicy.isNsfwSource(packageId: ext.packageId)
    }

    /// Truyện đang chạy AI (bắt đầu gần nhất lên đầu) rồi truyện có kết quả chưa xem (xong gần nhất lên đầu). Bỏ entry
    /// chỉ còn giữ nút "Thử lại".
    nonisolated private static func aiTasks(from runs: [String: AIBookRunState]) -> [AITask] {
        let tasks = runs.values.compactMap { state -> AITask? in
            guard state.isRunning || state.unseenOutcome != nil else { return nil }
            return AITask(
                bookId: state.bookId,
                bookTitle: state.bookTitle,
                taskTitle: state.taskTitle,
                startedAt: state.startedAt,
                outcome: state.isRunning ? nil : state.unseenOutcome,
                finishedAt: state.finishedAt
            )
        }
        let running = tasks.filter(\.isRunning).sorted { $0.startedAt > $1.startedAt }
        let unseen = tasks.filter { !$0.isRunning }.sorted { ($0.finishedAt ?? $0.startedAt) > ($1.finishedAt ?? $1.startedAt) }
        return running + unseen
    }

    /// Trợ lý AI dùng được khi có truyện đang chạy hoặc có kết quả chưa xem (1.3.630) **và** không có màn AI nào đang
    /// mở. Chạm dòng thì menu sang trang "Tác vụ AI" (1.3.558). Một truyện: tên truyện + tác vụ / "Đã xong — bấm để
    /// xem"; nhiều truyện: số truyện đang chạy và chưa xem.
    private func aiItem() -> FloatingHubItem {
        let tasks = visibleAITasks
        let usable = !tasks.isEmpty && !aiState.isFullScreenPresented
        let detail: String
        var headline = ""
        var tone = FloatingHubItem.DetailTone.normal
        let runningCount = tasks.filter(\.isRunning).count
        let unseenCount = tasks.count - runningCount
        if tasks.count == 1, let task = tasks.first {
            headline = task.bookTitle
            detail = task.detailText
            tone = task.detailTone
        } else if runningCount > 0, unseenCount > 0 {
            detail = "\(runningCount) đang chạy · \(unseenCount) chưa xem"
        } else if runningCount > 1 {
            detail = "\(runningCount) truyện đang chạy"
        } else if unseenCount > 1 {
            detail = "\(unseenCount) truyện chưa xem"
        } else {
            detail = "Không có tác vụ"
        }
        return FloatingHubItem(
            kind: .ai,
            isEnabled: usable,
            headline: headline,
            detail: detail,
            detailTone: tone,
            isActive: usable
        )
    }

    /// "5 đang chạy · 1 chờ · 2 chưa đọc" (1.3.967, mockup A anh Bửu duyệt) — bỏ vế nào bằng 0; không có gì thì nói rõ
    /// là trống.
    private func notificationDetail(inbox: NotificationInboxPresenceReader.Snapshot) -> String {
        var parts: [String] = []
        if inbox.runningCount > 0 { parts.append("\(inbox.runningCount) đang chạy") }
        if inbox.pendingCount > 0 { parts.append("\(inbox.pendingCount) chờ") }
        if inbox.unreadCount > 0 {
            parts.append("\(inbox.unreadCount > 99 ? "99+" : "\(inbox.unreadCount)") chưa đọc")
        }
        return parts.isEmpty ? "Không có thông báo mới" : parts.joined(separator: " · ")
    }
}
