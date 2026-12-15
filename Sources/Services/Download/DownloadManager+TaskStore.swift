import Foundation
import SwiftData

/// Phần CRUD/DB và phát tiến độ của `DownloadManager`.
///
/// Tách khỏi `DownloadManager.swift` (đang vượt baseline dòng) và đồng thời bỏ ba việc dư từng chạy **mỗi chương**:
/// tạo `ModelContext` mới, `fetch(FetchDescriptor<DownloadTaskModel>())` toàn bảng, và `save()` (một fsync).
/// Với truyện vài nghìn chương, ba việc đó cộng lại là nguồn chậm chính của cả tải và xuất TXT — kể cả khi xuất
/// từ cache và không có một request mạng nào.
extension DownloadManager {

    // MARK: - Context dùng lại

    /// `ModelContext` dùng chung cho mọi CRUD của task, tạo một lần rồi giữ lại.
    internal func taskStoreContext() -> ModelContext? {
        if let taskContext { return taskContext }
        guard let container else { return nil }
        let context = ModelContext(container)
        context.autosaveEnabled = false
        taskContext = context
        return context
    }

    /// Lấy đúng một hàng theo `id` thay vì nạp cả bảng rồi `first(where:)`.
    /// `id` là `UUID` nên `#Predicate` an toàn ở đây (bug bộ dịch predicate của SQLite iOS 17 chỉ với chuỗi).
    internal func fetchTaskModel(taskId: UUID, in context: ModelContext) -> DownloadTaskModel? {
        var descriptor = FetchDescriptor<DownloadTaskModel>(predicate: #Predicate<DownloadTaskModel> { $0.id == taskId })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    /// Cập nhật một task trong DB.
    ///
    /// - Parameter coalesce: `true` cho các bước tiến độ trung gian — thay đổi vẫn được áp vào model ngay, nhưng
    ///   `save()` bị gộp lại: chỉ ghi khi đã cách lần ghi trước ≥ `taskSaveCoalesceInterval`. Mọi trạng thái cuối
    ///   (`markCompleted` / `markFailed` / `markCancelled` / huỷ / retry) truyền `false` để ghi chắc chắn.
    internal func updateTaskInDB(taskId: UUID, coalesce: Bool = false, updateBlock: (DownloadTaskModel) -> Void) {
        guard let context = taskStoreContext(),
              let model = fetchTaskModel(taskId: taskId, in: context) else { return }
        updateBlock(model)

        let now = CFAbsoluteTimeGetCurrent()
        if coalesce && now - lastTaskSaveAt < Self.taskSaveCoalesceInterval { return }
        try? context.save()
        lastTaskSaveAt = now
    }

    // MARK: - Vòng đời task

    public func initialize(container: ModelContainer) {
        self.container = container

        guard let context = taskStoreContext() else { return }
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
    }

    public func deleteTask(taskId: UUID) {
        // Chụp trước khi huỷ: tác vụ xuất đang chạy / chờ tự dọn file tạm khi bị huỷ (và `markExportCompleted` xoá bản vừa
        // ghi xong của tác vụ đã bị xoá), nên chỉ tác vụ xuất đã kết thúc mới cần xoá file ở đây.
        let finishedExport = tasks.first { $0.id == taskId && $0.taskType.isExport && !$0.isActive }
        cancelTask(taskId: taskId)

        if let context = taskStoreContext(), let model = fetchTaskModel(taskId: taskId, in: context) {
            context.delete(model)
            try? context.save()
            lastTaskSaveAt = CFAbsoluteTimeGetCurrent()
        }
        lastProgressPublishAt.removeValue(forKey: taskId)
        VideoDownloadRequestStore.remove(taskIds: [taskId])
        DownloadStartChapterStore.remove(taskIds: [taskId])

        if let idx = tasks.firstIndex(where: { $0.id == taskId }) {
            tasks.remove(at: idx)
        }
        if let finishedExport {
            removeExportFiles(storedPaths: finishedExport.exportFilePath.map { [$0] } ?? [], taskIds: [taskId])
        }
    }

    public func retryTask(taskId: UUID) {
        guard let idx = tasks.firstIndex(where: { $0.id == taskId }) else { return }
        let task = tasks[idx]
        guard task.status == .failed || task.status == .cancelled else { return }

        cancelledTaskIds.remove(taskId)
        lastProgressPublishAt.removeValue(forKey: taskId)

        tasks[idx].status = .pending
        tasks[idx].isCancelled = false
        tasks[idx].progressCount = 0
        tasks[idx].errorMessage = nil

        if let container = self.container {
            updateTaskInDB(taskId: taskId) { model in
                model.statusRaw = TaskStatus.pending.rawValue
                model.isCancelled = false
                model.progressCount = 0
                model.errorMessage = nil
            }
            runNextTasksIfNeeded(container: container)
        }
    }

    public func clearFinishedTasks() {
        let finishedTasks = tasks.filter { task in
            task.status == .completed || task.status == .failed || task.status == .cancelled
        }
        let taskIdsToRemove = finishedTasks.map { $0.id }
        let finishedExports = finishedTasks.filter { $0.taskType.isExport }

        tasks.removeAll { task in
            taskIdsToRemove.contains(task.id)
        }
        VideoDownloadRequestStore.remove(taskIds: taskIdsToRemove)
        DownloadStartChapterStore.remove(taskIds: taskIdsToRemove)

        if let context = taskStoreContext() {
            for taskId in taskIdsToRemove {
                if let model = fetchTaskModel(taskId: taskId, in: context) {
                    context.delete(model)
                }
                lastProgressPublishAt.removeValue(forKey: taskId)
            }
            try? context.save()
            lastTaskSaveAt = CFAbsoluteTimeGetCurrent()
        }

        // Dọn tác vụ xuất ⇒ dọn luôn file xuất của chúng. Không còn tác vụ xuất nào chạy / chờ ⇒ dọn cả mục mồ côi trong
        // `Exports/` (bản xuất của các lần dọn trước, file tạm `.part`).
        let hasActiveExport = tasks.contains { $0.taskType.isExport }
        removeExportFiles(
            storedPaths: finishedExports.compactMap(\.exportFilePath),
            taskIds: finishedExports.map(\.id),
            orphanKeeping: hasActiveExport ? nil : tasks.compactMap(\.exportFilePath)
        )
    }

    /// Như `clearFinishedTasks()` nhưng **chỉ tác vụ xuất** đã xong/lỗi/huỷ — nút "Xoá" của loại "File xuất" ở màn Dung
    /// lượng (1.3.728). Xoá hàng + file của chúng, rồi mục mồ côi trong `Exports/` khi không còn tác vụ xuất nào chạy /
    /// chờ. **Đợi** xoá file xong (khác `removeExportFiles`) để màn đo lại ra số mới; không tự báo toast. Trả số bản đã xoá.
    @MainActor
    @discardableResult
    public func clearFinishedExportTasks() async -> Int {
        let finishedExports = tasks.filter { task in
            task.taskType.isExport && (task.status == .completed || task.status == .failed || task.status == .cancelled)
        }
        let taskIds = finishedExports.map(\.id)
        if !taskIds.isEmpty {
            tasks.removeAll { taskIds.contains($0.id) }
            VideoDownloadRequestStore.remove(taskIds: taskIds)
            DownloadStartChapterStore.remove(taskIds: taskIds)
            if let context = taskStoreContext() {
                for taskId in taskIds {
                    if let model = fetchTaskModel(taskId: taskId, in: context) {
                        context.delete(model)
                    }
                    lastProgressPublishAt.removeValue(forKey: taskId)
                }
                try? context.save()
                lastTaskSaveAt = CFAbsoluteTimeGetCurrent()
            }
        }
        let storedPaths = finishedExports.compactMap(\.exportFilePath)
        let orphanKeeping: [String]? = tasks.contains { $0.taskType.isExport } ? nil : tasks.compactMap(\.exportFilePath)
        let removed = await Task.detached(priority: .utility) { () -> Int in
            var removed = ExportFileCleaner.removeExports(storedPaths: storedPaths, taskIds: taskIds)
            if let orphanKeeping {
                removed += ExportFileCleaner.removeOrphans(keepingStoredPaths: orphanKeeping)
            }
            return removed
        }.value
        if removed > 0 {
            AppLogger.shared.log("🧹 [DownloadManager] Màn Dung lượng xoá \(removed) bản xuất trong Documents/Exports")
        }
        return removed
    }

    /// Xoá file xuất của các tác vụ vừa bị xoá / dọn — trên luồng nền (thư mục video có thể hàng nghìn đoạn HLS) và **sau**
    /// khi CSDL đã lưu, cùng thứ tự với `BookStorageManager`. `orphanKeeping != nil` ⇒ xoá luôn mọi mục khác trong
    /// `Exports/` không thuộc các đường dẫn đó. Có xoá bản xuất nào thì báo một toast.
    private func removeExportFiles(storedPaths: [String], taskIds: [UUID], orphanKeeping: [String]? = nil) {
        guard !storedPaths.isEmpty || !taskIds.isEmpty || orphanKeeping != nil else { return }
        Task.detached(priority: .utility) {
            var removed = ExportFileCleaner.removeExports(storedPaths: storedPaths, taskIds: taskIds)
            if let orphanKeeping {
                removed += ExportFileCleaner.removeOrphans(keepingStoredPaths: orphanKeeping)
            }
            guard removed > 0 else { return }
            AppLogger.shared.log("🧹 [DownloadManager] Đã xoá \(removed) bản xuất trong Documents/Exports")
            DownloadPresentationEventCenter.shared.send(.showToast(message: "Đã xoá \(removed) file xuất trong Documents/Exports.", type: .info))
        }
    }

    /// Còn tác vụ tải/xuất nào chưa tới trạng thái cuối không. Màn Thông báo và hub nổi dùng để biết "đang chạy
    /// tác vụ"; tính trên `tasks` đã nằm trong RAM, không chạm CSDL.
    public var hasActiveTasks: Bool {
        tasks.contains(where: \.isActive)
    }

    public func isTaskCancelled(taskId: UUID) -> Bool {
        if cancelledTaskIds.contains(taskId) {
            return true
        }
        return tasks.first(where: { $0.id == taskId })?.isCancelled ?? false
    }

    // MARK: - Tiến độ & trạng thái cuối

    /// Cập nhật tiến độ của một task.
    ///
    /// Mảng `@Published tasks` chỉ được sửa tối đa ~10 lần/giây (`progressPublishInterval`) — giá trị cuối,
    /// bước đầu tiên và mọi thay đổi trạng thái/tổng số luôn được phát — nên progress bar vẫn mượt mà SwiftUI
    /// không phải render lại một lần cho mỗi chương. CSDL chỉ cần tiến độ để hiện lại sau khi app bị tắt giữa chừng ⇒
    /// ghi khi đổi trạng thái / bước cuối và mỗi `progressPersistInterval` (1.3.965). Trước đó **mỗi chương** một lần fetch
    /// `#Predicate` trên main cộng `save()` mỗi giây — lần lưu nào cũng có thể đánh thức `@Query` của màn đang mở
    /// (Reader, Kệ) ⇒ nghi là nhịp giật của mục lục Reader lúc đang tải.
    @MainActor
    internal func updateProgress(taskId: UUID, progress: Int, total: Int) {
        guard let index = tasks.firstIndex(where: { $0.id == taskId }) else { return }
        DownloadRateEstimator.shared.record(taskId: taskId, progress: progress, total: total) // trước nhịp phát

        let isFinalStep = total > 0 && progress >= total
        let isStateChange = tasks[index].status != .running || tasks[index].totalCount != total
        let now = CFAbsoluteTimeGetCurrent()
        let shouldPublish = isFinalStep || isStateChange || progress == 0
            || now - (lastProgressPublishAt[taskId] ?? 0) >= Self.progressPublishInterval

        if shouldPublish {
            tasks[index].progressCount = progress
            tasks[index].totalCount = total
            tasks[index].status = .running
            lastProgressPublishAt[taskId] = now
        }

        guard isFinalStep || isStateChange || progress == 0
            || now - (lastProgressPersistAt[taskId] ?? 0) >= Self.progressPersistInterval else { return }
        lastProgressPersistAt[taskId] = now
        updateTaskInDB(taskId: taskId) { model in
            model.progressCount = progress
            model.totalCount = total
            model.statusRaw = TaskStatus.running.rawValue
        }
    }

    @MainActor
    internal func markCompleted(taskId: UUID, exportFilePath: String? = nil) {
        guard let index = tasks.firstIndex(where: { $0.id == taskId }) else { return }
        tasks[index].status = .completed
        if let path = exportFilePath {
            tasks[index].exportFilePath = path
        }
        lastProgressPublishAt.removeValue(forKey: taskId)

        updateTaskInDB(taskId: taskId) { model in
            model.statusRaw = TaskStatus.completed.rawValue
            if let path = exportFilePath {
                model.exportFilePath = path
            }
        }

        let title = tasks[index].displayBookTitle
        let type = tasks[index].displayTypeName
        tasks[index].mediaDetail = nil
        DownloadPresentationEventCenter.shared.send(.showToast(message: "Đã xong: \(type) '\(title)' thành công!", type: .success))
    }

    /// Đổi giai đoạn của một tác vụ xuất. Chỉ là trạng thái hiển thị (không ghi CSDL) nên không cần
    /// coalesce: mỗi tác vụ đi qua tối đa 3 giai đoạn.
    @MainActor
    internal func updateExportStage(taskId: UUID, stage: ExportStage) {
        guard let index = tasks.firstIndex(where: { $0.id == taskId }) else { return }
        tasks[index].exportStage = stage
    }

    /// Kết thúc một tác vụ **xuất**: lưu đường dẫn artifact, ghi dòng tổng kết nếu bản xuất thiếu chương,
    /// rồi phát `exportReady` để tầng Views mở share sheet.
    ///
    /// Tách khỏi `markCompleted` vì tác vụ xuất chỉ được coi là xong khi đã có file thật trên đĩa —
    /// `DownloadManager.executeTask` kiểm `artifact.exists` trước khi gọi hàm này.
    @MainActor
    internal func markExportCompleted(taskId: UUID, artifact: ExportArtifact, summary: String?) {
        let path = artifact.fileURL.path
        // Tác vụ bị xoá / dọn đúng lúc đang ghi file cuối ⇒ không còn ai giữ đường dẫn: xoá luôn bản vừa xong.
        guard tasks.contains(where: { $0.id == taskId }) else {
            removeExportFiles(storedPaths: [path], taskIds: [])
            return
        }
        markCompleted(taskId: taskId, exportFilePath: path)
        guard let index = tasks.firstIndex(where: { $0.id == taskId }) else { return }
        tasks[index].exportStage = .readyToShare
        tasks[index].exportSummary = summary
        if let summary {
            DownloadPresentationEventCenter.shared.send(.showToast(message: summary, type: .info))
        }
        DownloadPresentationEventCenter.shared.send(
            .exportReady(filePath: path, bookTitle: tasks[index].bookTitle)
        )
    }

    @MainActor
    internal func markFailed(taskId: UUID, error: String) {
        guard let index = tasks.firstIndex(where: { $0.id == taskId }) else { return }
        tasks[index].status = .failed
        tasks[index].errorMessage = error
        lastProgressPublishAt.removeValue(forKey: taskId)

        updateTaskInDB(taskId: taskId) { model in
            model.statusRaw = TaskStatus.failed.rawValue
            model.errorMessage = error
        }

        let title = tasks[index].displayBookTitle
        let type = tasks[index].displayTypeName
        tasks[index].mediaDetail = nil
        DownloadPresentationEventCenter.shared.send(.showToast(message: "Lỗi \(type) '\(title)': \(error)", type: .error))
    }

    @MainActor
    internal func markCancelled(taskId: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == taskId }) else { return }
        tasks[index].status = .cancelled
        lastProgressPublishAt.removeValue(forKey: taskId)

        updateTaskInDB(taskId: taskId) { model in
            model.statusRaw = TaskStatus.cancelled.rawValue
        }

        let title = tasks[index].displayBookTitle
        let type = tasks[index].displayTypeName
        tasks[index].mediaDetail = nil
        DownloadPresentationEventCenter.shared.send(.showToast(message: "Đã hủy tác vụ: \(type) '\(title)'", type: .info))
    }
}

extension DownloadTask {
    /// Đang chạy hoặc đang chờ trong hàng đợi — tức chưa tới trạng thái cuối (xong / lỗi / huỷ).
    public var isActive: Bool {
        status == .running || status == .pending
    }

    /// Bản xuất còn trên đĩa (file, hoặc thư mục với video nhiều tập); `nil` khi tác vụ không có hay file đã mất. Dựng lại
    /// theo `Exports/` của lần chạy này vì `exportFilePath` lưu tuyệt đối (`ExportFileCleaner.resolvedURL`).
    public var existingExportURL: URL? {
        guard let path = exportFilePath,
              let url = ExportFileCleaner.resolvedURL(storedPath: path),
              FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    /// Tên truyện trong toast kết quả: phồn → giản + dịch theo ba cấp của popup dịch (`ChineseTextPipeline`) — cùng luật
    /// với dòng tác vụ ở màn Thông báo.
    var displayBookTitle: String {
        ChineseTextPipeline.meta(bookTitle, ChineseTextPipeline.options(bookId: bookId, packageId: extensionPackageId))
    }
}
