import Foundation

/// Xếp hàng + dọn task nạp trước của engine remote (TTS tiện ích).
///
/// Mỗi đoạn một lượt qua `startPrefetchTask` — JavaScript của tiện ích chỉ có `execute(text, voice)` một đoạn một lần gọi.
/// Nạp gộp nhiều đoạn trong một request từng có cho Google TTS (API nhận mảng `textParts`); Google TTS đã gỡ
/// (`GoogleTTSRetirement`) nên đường gộp bỏ theo.
///
/// Bất biến: mọi lượt tổng hợp remote đi qua `RemoteTTSSynthesisCoordinator` (một lượt tại một thời điểm), retry chỉ ở một
/// tầng — bên trong coordinator (`RemoteTTSAttemptPolicy`).
@MainActor
extension TTSManager {

    /// Dọn task nạp trước ngoài cửa sổ. **Không** huỷ task còn phục vụ một index trong cửa sổ: một task có thể đứng tên
    /// nhiều index (khuôn cũ của nạp gộp), huỷ theo index sẽ giết luôn phần còn cần cho các đoạn còn lại.
    internal func pruneRemotePrefetchTasks(keeping targetIndices: [Int]) {
        let keep = Set(targetIndices)
        let keptTasks = Set(prefetchTasks.filter { keep.contains($0.key) }.map { $0.value })

        for (index, task) in Array(prefetchTasks) where !keep.contains(index) {
            if !keptTasks.contains(task) {
                task.cancel()
            }
            prefetchTasks.removeValue(forKey: index)
            prefetchTaskGenerations.removeValue(forKey: index)
        }
    }

    /// Cửa vào duy nhất của việc xếp hàng nạp trước cho engine remote. Đang đọc giọng dự phòng (1.3.945) thì nhánh dự
    /// phòng nằm trong `startPrefetchTask`.
    internal func dispatchRemotePrefetch(for targetIndices: [Int]) {
        let missing = targetIndices.filter { preloadedData[$0] == nil && prefetchTasks[$0] == nil }
        for index in missing {
            startPrefetchTask(for: index)
        }
    }
}
