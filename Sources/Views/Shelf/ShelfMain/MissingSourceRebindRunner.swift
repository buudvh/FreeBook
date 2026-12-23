import SwiftUI
import SwiftData

/// Phần View của một lượt chuyển truyện mất nguồn (`MissingSourceRebindCoordinator.run`): chạy trong `Task` không gắn
/// vòng đời view (rời màn giữa chừng vẫn báo toast), rồi làm nốt các bước thuộc tầng View — chuyển phiên AI sang truyện
/// mới khi lượt đi luồng Đổi nguồn (`AIRuntimeCoordinator` ở tầng View, như `SearchView+SourceChange`) và toast mở trang
/// kết quả từng truyện ở sheet hub (`FloatingHubRebindResultsPage`).
/// Dùng chung cho lượt dò ở Kệ (`MissingSourceRebindProbe`), nút "Chuyển" ở mục "Cần xem" của sheet hub
/// (`FloatingHubNoticeSection`) và sheet nhấn giữ (`MissingSourceRebindActionRows`).
@MainActor
enum MissingSourceRebindRunner {
    static func start(
        _ candidates: [MissingSourceRebindCoordinator.Candidate],
        isInteractive: Bool,
        requiresShelfRoot: Bool,
        context: ModelContext
    ) {
        guard !candidates.isEmpty else { return }
        if isInteractive && (MissingSourceRebindCoordinator.shared.isRunning || BookSourceChangeCoordinator.shared.isRunning) {
            ToastManager.shared.show(message: "Đang có lượt đổi nguồn khác chạy, thử lại sau ít giây", type: .info)
            return
        }
        // Chi tiết khớp `Book` theo cặp (link, tiện ích cũ) ⇒ tra theo cặp của từng truyện (`OpenBookScreenRegistry`).
        let detailKeys = Dictionary(
            candidates.map { ($0.bookId, (detailUrl: $0.detailUrl, packageId: $0.oldPackageId)) },
            uniquingKeysWith: { first, _ in first }
        )
        Task { @MainActor in
            let report = await MissingSourceRebindCoordinator.shared.run(
                candidates,
                isInteractive: isInteractive,
                requiresShelfRoot: requiresShelfRoot,
                context: context,
                isBookOpen: { bookId in
                    ReaderView.activeBookId == bookId
                        || ReaderSessionRestoreStore.isRestoring(bookId: bookId)
                        || OpenBookScreenRegistry.isOpen(
                            bookId: bookId,
                            detailUrl: detailKeys[bookId]?.detailUrl,
                            packageId: detailKeys[bookId]?.packageId
                        )
                },
                onBookIdChanged: { oldBookId, newBookId in
                    AIRuntimeCoordinator.shared.migrateLastSession(from: oldBookId, to: newBookId)
                }
            )
            showToast(report)
        }
    }

    /// Toast ngắn theo số đã kiểm lại; từng truyện được / lỗi nằm ở trang "Kết quả chuyển nguồn" của sheet hub, chạm toast là
    /// mở (1.3.1413). Lượt tự chuyển chỉ gặp lại lỗi cũ đã báo ⇒ không toast (thử lại ở mỗi lần mở app, báo mãi là phiền).
    private static func showToast(_ report: MissingSourceRebindCoordinator.Report) {
        let switched = report.results.filter(\.isSwitched)
        let failures = report.results.filter { !$0.isSwitched }
        guard !switched.isEmpty || report.hasNewFailure else { return }

        let message: String
        let type: ToastType
        if report.results.count == 1, let only = report.results.first {
            message = "“\(displayTitle(only))”: \(only.detail)"
            type = only.isSwitched ? .success : (only.status == .bookOpen ? .info : .error)
        } else if failures.isEmpty {
            message = "Đã chuyển nguồn \(switched.count) truyện"
            type = .success
        } else if switched.isEmpty {
            message = "\(failures.count) truyện chưa chuyển được nguồn"
            type = .error
        } else {
            message = "Đã chuyển nguồn \(switched.count) truyện, \(failures.count) truyện chưa được"
            type = .info
        }
        ToastManager.shared.show(message: message, type: type, onTap: {
            FloatingHubWindowManager.shared.openRebindResults()
        })
    }

    /// Tên theo ba cấp của popup dịch + phồn → giản, tính với nguồn của truyện **sau** lượt chuyển.
    static func displayTitle(_ result: MissingSourceRebindResult) -> String {
        BookDisplayTranslation.title(
            result.title,
            BookDisplayTranslation.options(bookId: result.bookId, packageId: result.packageId)
        )
    }
}
