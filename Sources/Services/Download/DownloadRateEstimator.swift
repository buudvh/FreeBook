import Foundation

/// Tốc độ tải + thời gian còn lại của tác vụ tải truyện ("~4 chương/phút · còn ~1 giờ 10 phút") — tab Tải, hub, màn
/// Thông báo cùng đọc một chỗ (`DownloadTask.rateEstimateText`).
///
/// - Mẫu = `(thời điểm, progressCount)` ghi ở **mọi** lần `DownloadManager.updateProgress` (trước nhịp phát ~10 lần/giây
///   của `@Published tasks`), chỉ khi tiến độ đổi.
/// - Tốc độ = trung bình trượt trên các mẫu trong `window` gần nhất — nhưng **luôn giữ** `minimumSamples` mẫu mới nhất
///   (`windowed`), nên tác vụ chậm (vd truyện tranh ~100 s / chương, chưa tới 3 mẫu trong 180 s) vẫn có ước tính:
///   (tiến độ mới nhất − cũ nhất) / (bây giờ − mốc cũ nhất) — tính tới **bây giờ** nên tải đứng lâu thì tốc độ tụt dần.
///   Màn hình chỉ vẽ lại khi `tasks` phát (tiến độ đổi) ⇒ lúc tải đứng, dòng chữ giữ số cũ tới bước kế.
/// - Bước tới sát bước trước (< `instantStepGap`) = chương đã có sẵn trong kho đi qua gần như tức thì (tải tiếp sau khi
///   tắt app, chương đã đọc) ⇒ **không** tính là đã tải: dời mọi mẫu lên đúng phần tiến độ đó, mốc cuối lấy thời điểm
///   này. Không vậy thì tải tiếp 150 chương có sẵn trong 2 s rồi tải thật 4 chương/phút sẽ báo "~300 chương/phút" suốt
///   cửa sổ 3 phút. Nguồn thật sự nhanh hơn ~400 chương/phút cũng bị coi như vậy ⇒ không hiện ước tính (xong rất nhanh).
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
    /// Khoảng cách tối đa giữa hai bước để coi bước sau là chương có sẵn (đọc kho, không qua mạng).
    private static let instantStepGap: TimeInterval = 0.15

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
            } else if now - last.time < Self.instantStepGap {
                // Chương có sẵn: phần tiến độ này không phải "đã tải" ⇒ dời cả dãy lên, mốc cuối = bây giờ (bước kế so
                // khoảng cách với bước này; dãy chỉ có mốc đầu thì thời gian của loạt có sẵn cũng không bị tính).
                let jump = progress - last.progress
                var shifted = list.dropLast().map { Sample(time: $0.time, progress: $0.progress + jump) }
                shifted.append(Sample(time: now, progress: progress))
                samples[taskId] = shifted
                return
            }
        }
        list.append(Sample(time: now, progress: progress))
        list = Self.windowed(list, now: now)
        if list.count > Self.maxSamples { list.removeFirst(list.count - Self.maxSamples) }
        samples[taskId] = list
    }

    /// Ước tính cho tác vụ đang chạy; `nil` khi chưa đủ mẫu.
    func estimate(taskId: UUID, progress: Int, total: Int,
                  now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Estimate? {
        guard total > 0, progress < total else { return nil }
        lock.lock()
        let list = Self.windowed(samples[taskId] ?? [], now: now)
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

    /// Mẫu trong `window` gần nhất, nhưng luôn giữ `minimumSamples` mẫu mới nhất (cắt cứng theo cửa sổ thì tác vụ chậm
    /// hơn ~1 chương / 90 s không bao giờ đủ mẫu ⇒ không bao giờ hiện ước tính).
    private static func windowed(_ list: [Sample], now: TimeInterval) -> [Sample] {
        let keepFrom = max(0, list.count - minimumSamples)
        guard let firstInWindow = list.firstIndex(where: { now - $0.time <= window }) else {
            return Array(list.suffix(minimumSamples))
        }
        return Array(list[min(firstInWindow, keepFrom)...])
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
