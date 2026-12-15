import Foundation

/// Tốc độ tải + thời gian còn lại của tác vụ tải truyện ("~4 chương/phút · còn ~1 giờ 10 phút") — tab Tải, hub, màn
/// Thông báo cùng đọc một chỗ (`DownloadTask.rateEstimateText`).
///
/// - Mẫu = `(thời điểm, progressCount)` ghi ở **mọi** lần `DownloadManager.updateProgress` (trước nhịp phát ~10 lần/giây
///   của `@Published tasks`), chỉ khi tiến độ đổi.
/// - Tốc độ = trung bình trượt trên các mẫu trong `window` gần nhất: (tiến độ mới nhất − cũ nhất) / (bây giờ − mốc cũ
///   nhất) — tính tới **bây giờ** nên tải đứng lâu thì tốc độ tụt dần, thời gian còn lại tăng theo.
/// - Chưa đủ mẫu (< `minimumSamples` lần đổi tiến độ hoặc trải chưa tới `minimumSpan` giây) ⇒ `nil`, màn hình ẩn phần này.
/// - Tiến độ lùi (thử lại từ 0) / xong hết ⇒ xoá mẫu của tác vụ; tác vụ im quá `staleAfter` bị dọn ở lần ghi kế.
///
/// Tải vẫn tuần tự — đây chỉ là đồng hồ đo. Đọc / ghi được từ thread bất kỳ (khoá `NSLock`).
final class DownloadRateEstimator: @unchecked Sendable {
    static let shared = DownloadRateEstimator()

    struct Estimate: Equatable {
        /// Số mục (chương) mỗi phút.
        let itemsPerMinute: Double
        /// Số giây còn lại ước tính.
        let remainingSeconds: Double
    }

    private struct Sample {
        let time: TimeInterval
        let progress: Int
    }

    static let window: TimeInterval = 180
    static let minimumSamples = 3
    static let minimumSpan: TimeInterval = 20
    private static let maxSamples = 120
    private static let staleAfter: TimeInterval = 600

    private let lock = NSLock()
    private var samples: [UUID: [Sample]] = [:]

    private init() {}

    /// Ghi một mốc tiến độ (gọi ở `DownloadManager.updateProgress`).
    func record(taskId: UUID, progress: Int, total: Int, now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        lock.lock()
        defer { lock.unlock() }
        pruneStale(now: now)
        if total > 0, progress >= total {
            samples.removeValue(forKey: taskId)
            return
        }
        var list = samples[taskId] ?? []
        if let last = list.last {
            if progress < last.progress {
                list.removeAll() // thử lại / tải lại từ đầu
            } else if progress == last.progress {
                return // chỉ ghi khi tiến độ đổi
            }
        }
        list.append(Sample(time: now, progress: progress))
        list.removeAll { now - $0.time > Self.window }
        if list.count > Self.maxSamples { list.removeFirst(list.count - Self.maxSamples) }
        samples[taskId] = list
    }

    /// Ước tính cho tác vụ đang chạy; `nil` khi chưa đủ mẫu.
    func estimate(taskId: UUID, progress: Int, total: Int,
                  now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Estimate? {
        guard total > 0, progress < total else { return nil }
        lock.lock()
        let list = (samples[taskId] ?? []).filter { now - $0.time <= Self.window }
        lock.unlock()
        guard list.count >= Self.minimumSamples, let first = list.first, let last = list.last else { return nil }
        let span = max(now, last.time) - first.time
        let done = last.progress - first.progress
        guard span >= Self.minimumSpan, done > 0 else { return nil }
        let perSecond = Double(done) / span
        return Estimate(
            itemsPerMinute: perSecond * 60,
            remainingSeconds: Double(total - max(progress, last.progress)) / perSecond
        )
    }

    /// "~4 chương/phút · còn ~1 giờ 10 phút".
    static func text(_ estimate: Estimate, unitNoun: String) -> String {
        "\(rateText(estimate.itemsPerMinute, unitNoun: unitNoun)) · còn \(durationText(estimate.remainingSeconds))"
    }

    private static func rateText(_ perMinute: Double, unitNoun: String) -> String {
        if perMinute >= 1 {
            return "~\(Int(perMinute.rounded())) \(unitNoun)/phút"
        }
        return "~\(max(1, Int((perMinute * 60).rounded()))) \(unitNoun)/giờ"
    }

    private static func durationText(_ seconds: Double) -> String {
        let minutes = Int((seconds / 60).rounded())
        if minutes < 1 { return "<1 phút" }
        if minutes < 60 { return "~\(minutes) phút" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "~\(hours) giờ" : "~\(hours) giờ \(rest) phút"
    }

    private func pruneStale(now: TimeInterval) {
        samples = samples.filter { _, list in
            guard let last = list.last else { return false }
            return now - last.time <= Self.staleAfter
        }
    }
}
