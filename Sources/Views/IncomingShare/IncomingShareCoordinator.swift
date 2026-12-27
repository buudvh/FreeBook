import SwiftData
import UIKit

/// Xử lý link / file app khác gửi vào: từ bảng Chia sẻ ("mở bằng"), từ tiện ích chia sẻ (`IncomingShareHandoff`), hoặc từ
/// LiveContainer (gửi thẳng link http(s) / đường dẫn file).
///
/// - Link: một tiện ích khớp ⇒ mở truyện; nhiều ⇒ hỏi; không có ⇒ trình duyệt trong app. Màn mới chồng lên màn đang xem.
/// - File: đi chung hàng đợi với file trình duyệt tải (`BrowserDownloadProcessor.enqueueShared`).
/// - App còn nạp từ điển hoặc đang khoá ⇒ giữ lại, vào được app mới xử lý.
@MainActor
final class IncomingShareCoordinator {
    static let shared = IncomingShareCoordinator()

    private enum Item {
        case link(String)
        case file(URL)
    }

    var modelContainer: ModelContainer?

    private var queue: [Item] = []
    private var isDraining = false
    /// Một lượt từ tiện ích tới bằng hai lối (link mở app và App Group) ⇒ chỉ xử lý một lần.
    private var handledIds: Set<UUID> = []
    /// LiveContainer có thể báo cùng một link qua cả `onOpenURL` lẫn `NSUserActivity`.
    private var lastLink: (link: String, date: Date)?

    private static let duplicateWindow: TimeInterval = 2
    private static let pollInterval: Duration = .milliseconds(300)
    private static let presenterAttempts = 20

    private init() {}

    /// Có link chờ mở ⇒ Kệ không mở lại truyện đọc dở lúc khởi động, kẻo hai màn tranh nhau.
    var hasPendingLink: Bool {
        queue.contains { if case .link = $0 { return true } else { return false } }
    }

    // MARK: - Nhận

    func receive(_ url: URL) {
        if url.isFileURL {
            // Chạm vào bản sao lưu của chính app trong app Tệp.
            if url.pathExtension.lowercased() == BackupPaths.fileExtension, BackupFolder.contains(url) {
                ToastManager.shared.show(message: "Bản này đã có sẵn trong Sao lưu & khôi phục.", type: .info)
                return
            }
            // Quyền đọc file chỉ chắc chắn có ngay lúc này.
            let isAccessing = url.startAccessingSecurityScopedResource()
            Task {
                await intakeFile(url, ownsSource: false)
                if isAccessing { url.stopAccessingSecurityScopedResource() }
            }
        } else if IncomingShareHandoff.isWebURL(url) {
            enqueueLink(url.absoluteString)
        } else if let parsed = IncomingShareHandoff.parse(url) {
            if let link = parsed.link {
                if let id = parsed.id, !handledIds.insert(id).inserted { return }
                enqueueLink(link)
            }
            collectPending()
        }
    }

    /// Lấy các lượt tiện ích chia sẻ đã cất. Gọi khi app active.
    func collectPending() {
        Task {
            let pending = await Task.detached(priority: .userInitiated) { IncomingShareHandoff.pending() }.value
            for entry in pending {
                let isNew = handledIds.insert(entry.payload.id).inserted
                if isNew, let link = entry.payload.link {
                    enqueueLink(link)
                } else if isNew, let fileURL = entry.fileURL {
                    await intakeFile(fileURL, ownsSource: true)
                } else if !isNew, entry.payload.link == nil {
                    // Lượt gọi trước còn đang chuyển file này.
                    continue
                }
                IncomingShareHandoff.discard(entry.directory)
            }
        }
    }

    private func intakeFile(_ url: URL, ownsSource: Bool) async {
        do {
            let local = try await Task.detached(priority: .userInitiated) {
                try IncomingShareFileIntake.adopt(url, ownsSource: ownsSource)
            }.value
            enqueue(.file(local))
        } catch {
            AppLogger.shared.log("❌ [IncomingShare] Không nhận được file .\(url.pathExtension.lowercased()): \(error.localizedDescription)")
            ToastManager.shared.show(message: "Không nhận được \(url.lastPathComponent): \(error.localizedDescription)", type: .error)
        }
    }

    private func enqueueLink(_ link: String) {
        let now = Date()
        if let lastLink, lastLink.link == link, now.timeIntervalSince(lastLink.date) < Self.duplicateWindow { return }
        lastLink = (link, now)
        enqueue(.link(link))
    }

    private func enqueue(_ item: Item) {
        queue.append(item)
        guard !isDraining else { return }
        isDraining = true
        Task {
            await drain()
            isDraining = false
        }
    }

    // MARK: - Xử lý

    private func drain() async {
        while !queue.isEmpty {
            await waitUntilReady()
            // Đọc trước, bỏ khỏi hàng sau: `hasPendingLink` phải còn đúng tới khi màn của link bắt đầu mở.
            guard let item = queue.first else { return }
            switch item {
            case .link(let link): await open(link)
            case .file(let url): await importFile(url)
            }
            queue.removeFirst()
        }
    }

    private func waitUntilReady() async {
        var hasWaited = false
        while !isReady {
            hasWaited = true
            try? await Task.sleep(for: Self.pollInterval)
        }
        // Màn chính vừa thay màn chờ / màn khoá vừa gỡ: cho chuyển cảnh xong.
        if hasWaited { try? await Task.sleep(for: .milliseconds(700)) }
    }

    private var isReady: Bool {
        TranslationManager.shared.isInitialized
            && !AppLockController.shared.isLocked
            && UIApplication.shared.applicationState == .active
    }

    private func importFile(_ url: URL) async {
        let fileName = url.lastPathComponent
        let ext = url.pathExtension.lowercased()
        let route = await Task.detached(priority: .userInitiated) { BrowserDownloadRoute.classify(fileURL: url) }.value
        AppLogger.shared.log("📥 [IncomingShare] File .\(ext) ⇒ \(route)")
        guard route != .share else {
            BrowserDownloadFiles.discard(url)
            ToastManager.shared.show(
                message: ext.isEmpty ? "Chưa hỗ trợ loại file này." : "Chưa hỗ trợ file .\(ext).", type: .info
            )
            return
        }
        if route == .shelf {
            ToastManager.shared.show(message: "Đang nhập \(fileName)…", type: .info, recordsInInbox: false)
        }
        BrowserDownloadProcessor.shared.enqueueShared(fileURL: url, fileName: fileName)
    }

    private func open(_ link: String) async {
        guard let modelContainer else {
            AppLogger.shared.log("❌ [IncomingShare] Chưa có ModelContainer, không mở được link")
            return
        }
        guard let top = await readyTopViewController() else {
            AppLogger.shared.log("❌ [IncomingShare] Không tìm được màn để mở link")
            ToastManager.shared.show(message: "Chưa mở được link, hãy chia sẻ lại.", type: .error)
            return
        }
        let candidates = ExtensionUrlMatcher.candidates(from: ExtensionLibraryRepository.shared.installed)
        let matches = ExtensionUrlMatcher.matches(for: link, in: candidates)
        AppLogger.shared.log("🔗 [IncomingShare] Link \(URL(string: link)?.host ?? "?") khớp \(matches.count) tiện ích")
        switch matches.count {
        case 0:
            presentBrowser(link, from: top, modelContainer: modelContainer)
        case 1:
            openBook(link, match: matches[0], modelContainer: modelContainer)
        default:
            presentChoice(link, matches: matches, from: top, modelContainer: modelContainer)
        }
        // Màn mới lên xong rồi mới tới lượt kế.
        try? await Task.sleep(for: .milliseconds(700))
    }

    private func openBook(_ link: String, match: ExtensionUrlMatcher.Match, modelContainer: ModelContainer) {
        openBook(link, packageId: match.ext.packageId, sourceName: match.ext.name, modelContainer: modelContainer)
    }

    private func openBook(_ link: String, packageId: String, sourceName: String, modelContainer: ModelContainer) {
        var host = ""
        if let url = URL(string: link), let scheme = url.scheme, let name = url.host { host = "\(scheme)://\(name)" }
        if ContentDetailRouter.openIfVideo(
            packageId: packageId, detailUrl: link, sourceName: sourceName, host: host, modelContainer: modelContainer
        ) { return }
        VideoWatchPagePresenter.openSharedBook(
            detailUrl: link, packageId: packageId, sourceName: sourceName, host: host, modelContainer: modelContainer
        )
    }

    private func presentChoice(
        _ link: String,
        matches: [ExtensionUrlMatcher.Match],
        from top: UIViewController,
        modelContainer: ModelContainer
    ) {
        let sheet = UIAlertController(title: "Mở link bằng tiện ích nào?", message: nil, preferredStyle: .actionSheet)
        for match in matches {
            sheet.addAction(UIAlertAction(title: match.ext.name, style: .default) { [weak self] _ in
                self?.openBook(link, match: match, modelContainer: modelContainer)
            })
        }
        sheet.addAction(UIAlertAction(title: "Mở trong trình duyệt", style: .default) { [weak self] _ in
            Task { @MainActor in
                guard let self, let top = await self.readyTopViewController() else { return }
                self.presentBrowser(link, from: top, modelContainer: modelContainer)
            }
        })
        sheet.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = top.view
            popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        top.present(sheet, animated: true)
    }

    private func presentBrowser(_ link: String, from top: UIViewController, modelContainer: ModelContainer) {
        let browser = IncomingShareBrowserController(link: link, modelContainer: modelContainer) { [weak self] detailUrl, packageId, sourceName in
            self?.openBook(detailUrl, packageId: packageId, sourceName: sourceName, modelContainer: modelContainer)
        }
        top.present(browser, animated: true)
    }

    private func readyTopViewController() async -> UIViewController? {
        for _ in 0..<Self.presenterAttempts {
            if let top = LegadoPresentationPresenter.topViewController() { return top }
            try? await Task.sleep(for: Self.pollInterval)
        }
        return nil
    }
}
