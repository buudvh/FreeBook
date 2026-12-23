import Foundation
import SwiftData

/// Nạp danh sách tác vụ tải / xuất lúc mở app. Tách khỏi `DownloadManager+TaskStore.swift` (sát trần 400 dòng) ở 1.3.1412.
extension DownloadManager {
    /// Nạp danh sách tác vụ từ CSDL; tác vụ còn chạy / chờ thành "Thất bại".
    ///
    /// Trả các tác vụ **vừa bị cắt vì app tắt** (giữ nguyên trạng thái chạy / chờ lúc đó) để `InterruptedWorkInboxRecorder` ghi
    /// vào màn Thông báo. Chỉ lượt gọi **đầu** của tiến trình mới trả: màn gốc dựng lại (iOS nối lại scene) gọi hàm này lần nữa
    /// khi app chưa hề tắt.
    @discardableResult
    public func initialize(container: ModelContainer) -> [DownloadTask] {
        let isFirstCall = self.container == nil
        self.container = container

        var interrupted: [DownloadTask] = []
        guard let context = taskStoreContext() else { return [] }
        do {
            let descriptor = FetchDescriptor<DownloadTaskModel>(sortBy: [SortDescriptor(\.createdAt, order: .forward)])
            let models = try context.fetch(descriptor)

            var loadedTasks: [DownloadTask] = []
            for model in models {
                var task = DownloadTask(
                    id: model.id,
                    bookId: model.bookId,
                    bookTitle: model.bookTitle,
                    bookCoverUrl: model.bookCoverUrl,
                    taskType: TaskType(rawValue: model.taskTypeRaw) ?? .download,
                    status: TaskStatus(rawValue: model.statusRaw) ?? .pending,
                    progressCount: model.progressCount,
                    totalCount: model.totalCount,
                    errorMessage: model.errorMessage,
                    isCancelled: model.isCancelled,
                    extensionPackageId: model.extensionPackageId,
                    detailUrl: model.detailUrl,
                    startFromCurrent: model.startFromCurrent,
                    // `ChapterLimitOption` là struct nên `init(rawValue:)` không thất bại: mọi số
                    // chương đã lưu (kể cả giá trị tuỳ chọn) đọc lại nguyên vẹn.
                    limit: ChapterLimitOption(rawValue: model.limitRaw),
                    translate: model.translate,
                    onlyExportCached: model.onlyExportCached,
                    exportFilePath: model.exportFilePath
                )

                if task.status == .running || task.status == .pending {
                    interrupted.append(task)
                    task.status = .failed
                    task.errorMessage = "Tác vụ bị dừng đột ngột (ứng dụng khởi động lại)"

                    model.statusRaw = TaskStatus.failed.rawValue
                    model.errorMessage = "Tác vụ bị dừng đột ngột (ứng dụng khởi động lại)"
                }

                loadedTasks.append(task)
            }
            try? context.save()
            lastTaskSaveAt = CFAbsoluteTimeGetCurrent()
            self.tasks = loadedTasks
        } catch {
            AppLogger.shared.log("❌ Error loading download tasks from DB: \(error.localizedDescription)")
        }
        _ = ExportFileCleaner.removeStagingLeftoversOnce
        return isFirstCall ? interrupted : []
    }
}
