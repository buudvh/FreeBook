import Combine
import UIKit

/// Đưa các việc đang chạy ra màn khoá / Trung tâm thông báo, mỗi việc một thẻ (`SystemProgressCard`, anh Bửu duyệt
/// 2026-12-27). iOS cũ hơn 26 hoặc iOS từ chối (LiveContainer) ⇒ không làm gì, app chạy như cũ.
///
/// - iOS chỉ cho mở thẻ lúc app đang hiện. Việc tới lượt khi app ở nền dùng lại thẻ của việc vừa xong, để hàng chờ tải
///   không đứng lại.
/// - Bấm dừng trên thẻ là huỷ việc, nếu việc có đường huỷ (anh Bửu 2026-12-27: "Cho nút dừng có dừng đi"). iOS thu thẻ
///   lại cũng đi đường này vì iOS không cho phân biệt ⇒ ghi một dòng ở màn Thông báo. Việc không huỷ được chỉ mất thẻ,
///   quay lại app mà còn chạy thì mở thẻ mới.
/// - Vòng nhịp 1 giây chỉ sống khi có việc chạy / chờ.
@MainActor
final class SystemProgressCoordinator {
    static let shared = SystemProgressCoordinator()

    /// Việc xong ở nền mà còn hàng chờ: giữ thẻ chừng này nhịp cho việc kế kịp bắt đầu.
    private static let reuseGraceTicks = 5

    private var mapper = SystemProgressItemMapper()
    private var cards: [String: SystemProgressCard] = [:]
    /// Số nhịp thẻ đã chờ việc kế, theo id của việc cũ.
    private var idleTicks: [String: Int] = [:]
    /// Việc đã thấy ở nhịp trước — việc xong trong ~1 giây không mở thẻ.
    private var seenIds: Set<String> = []
    /// Việc đã mất thẻ: không mở lại cho tới lần quay lại app sau.
    private var lostIds: Set<String> = []
    private var presence: NotificationInboxPresenceReader?
    private var cancellables = Set<AnyCancellable>()
    private var loop: Task<Void, Never>?
    private var isDisabled = false

    private init() {}

    /// Gọi lúc app lên màn đầu; gọi lại vô hại.
    func start() {
        guard presence == nil, SystemProgressCard.isAvailable else { return }
        let presence = NotificationInboxPresenceReader()
        self.presence = presence
        presence.$snapshot
            .map(\.hasRunningTask)
            .removeDuplicates()
            .filter { $0 }
            .sink { [weak self] _ in self?.startLoop() }
            .store(in: &cancellables)
        let center = NotificationCenter.default
        center.publisher(for: UIApplication.willResignActiveNotification)
            .sink { [weak self] _ in self?.tick(isLeavingApp: true) }
            .store(in: &cancellables)
        center.publisher(for: UIApplication.willEnterForegroundNotification)
            .sink { [weak self] _ in self?.lostIds.removeAll() }
            .store(in: &cancellables)
    }

    private func startLoop() {
        guard loop == nil, !isDisabled else { return }
        loop = Task { [weak self] in
            // Nhịp đầu sau 1 giây: `$snapshot` phát trước khi giá trị được ghi.
            repeat {
                try? await Task.sleep(for: .seconds(1))
            } while self?.tick() == true
            self?.loop = nil
        }
    }

    /// Trả `false` khi không còn gì để theo dõi.
    @discardableResult
    private func tick(isLeavingApp: Bool = false) -> Bool {
        guard !isDisabled else { return false }
        let items = mapper.items()
        let ids = Set(items.map(\.id))
        let isInBackground = UIApplication.shared.applicationState == .background

        settleFinishedCards(items: items, ids: ids, isInBackground: isInBackground)
        for item in items {
            if let card = cards[item.id] {
                card.update(title: item.title, subtitle: item.subtitle, fraction: item.fraction)
            } else if !isInBackground, isLeavingApp || seenIds.contains(item.id), !lostIds.contains(item.id) {
                openCard(for: item)
            }
        }
        seenIds = ids
        lostIds.formIntersection(ids)
        return !isDisabled && (!items.isEmpty || !cards.isEmpty || FloatingHubActivity.counts().pending > 0)
    }

    /// Thẻ của việc đã xong: ở nền thì chuyển cho việc chưa có thẻ, còn lại thì đóng.
    private func settleFinishedCards(items: [SystemProgressItemMapper.Item], ids: Set<String>, isInBackground: Bool) {
        var uncarded = items.filter { cards[$0.id] == nil && !lostIds.contains($0.id) }
        for (oldId, card) in cards where !ids.contains(oldId) {
            if isInBackground, card.isRunning {
                if !uncarded.isEmpty {
                    let next = uncarded.removeFirst()
                    cards[oldId] = nil
                    idleTicks[oldId] = nil
                    cards[next.id] = card
                    AppLogger.shared.log("📲 [SystemProgress] Dùng lại thẻ của \(oldId) cho \(next.id)")
                    continue
                }
                let waited = idleTicks[oldId, default: 0]
                if waited < Self.reuseGraceTicks, FloatingHubActivity.counts().pending > 0 {
                    idleTicks[oldId] = waited + 1
                    continue
                }
            }
            cards[oldId] = nil
            idleTicks[oldId] = nil
            card.finish(success: !SystemProgressItemMapper.didFail(id: oldId))
        }
    }

    private func openCard(for item: SystemProgressItemMapper.Item) {
        guard !isDisabled else { return }
        let card = SystemProgressCard(title: item.title, subtitle: item.subtitle) { [weak self] card, loss in
            self?.cardLost(card, loss)
        }
        cards[item.id] = card
        card.submit()
        card.update(title: item.title, subtitle: item.subtitle, fraction: item.fraction)
    }

    private func stopWork(id: String) {
        // App đang hiện thì không ai bấm được nút trên thẻ ⇒ iOS tự thu lại, việc chạy tiếp trong app.
        let isActive = UIApplication.shared.applicationState == .active
        guard !isActive, let item = mapper.items().first(where: { $0.id == id }), let cancel = item.cancel else {
            AppLogger.shared.log("📲 [SystemProgress] iOS đóng thẻ của \(id); việc không bị huỷ")
            return
        }
        AppLogger.shared.log("📲 [SystemProgress] Dừng \(id) từ thẻ (bấm dừng hoặc hệ thống thu lại)")
        FloatingHubActivity.perform(cancel)
        NotificationInboxManager.shared.record(
            message: "'\(item.name)' đã dừng từ thẻ tiến độ ở màn khoá. Muốn tiếp tục thì tải lại.",
            type: .info
        )
    }

    private func cardLost(_ card: SystemProgressCard, _ loss: SystemProgressCard.Loss) {
        guard let id = cards.first(where: { $0.value === card })?.key else { return }
        cards[id] = nil
        idleTicks[id] = nil
        lostIds.insert(id)
        switch loss {
        case .expired:
            stopWork(id: id)
        case .refused(let reason, let isPermanent):
            AppLogger.shared.log("📲 [SystemProgress] iOS không mở thẻ cho \(id): \(reason)")
            guard isPermanent else { return }
            isDisabled = true
            cards.values.forEach { $0.finish(success: true) }
            cards.removeAll()
            AppLogger.shared.log("📲 [SystemProgress] Tắt thẻ tiến độ tới lần mở app sau")
        }
    }
}
