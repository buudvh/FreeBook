import Foundation

/// **Hàng việc** giữa lượt tổng hợp của TTS và phím tắt "Siri giọng hay" (2026-12-13).
///
/// - `synthesize(text:)` (từ `SiriShortcutTTSService`) đưa một việc vào hàng rồi chờ tiếng. Phím tắt không chạy (không
///   long-poll nào đang chờ, không lượt hỏi / gửi tiếng nào trong `recentContactSeconds`, không việc nào vừa được nhận
///   trong `claimedJobLifetime`) ⇒ ném `SiriShortcutTTSError.shortcutNotRunning` **ngay**, để giọng dự phòng tiếp quản
///   thay vì treo tới hết timeout.
/// - `GET /siri/next` (`handlePoll`): có việc ⇒ trả ngay; không ⇒ giữ kết nối tối đa `longPollSeconds` rồi trả rỗng.
/// - `POST /siri/audio` (`handleAudio`): trả tiếng cho đúng việc theo `id`; `id` cũ / đã huỷ ⇒ bỏ.
/// - Huỷ (`CancellationError`, hết giờ của `RemoteTTSAttemptPolicy`): việc **chưa** được nhận ⇒ bỏ khỏi hàng; việc **đã**
///   nhận ⇒ giữ thêm `claimedJobLifetime` để lượt thử lại cùng chữ **gộp** vào (phím tắt đang tạo đúng tiếng đó — tạo lại
///   là tốn gấp đôi). Không có vòng thử lại nào ở đây (retry thuộc coordinator).
///
/// Mọi trạng thái chỉ chạm trên `queue` (chung với `SiriShortcutHTTPServer`); UI đọc `status()` (bản sao dưới khoá).
final class SiriShortcutJobHub: @unchecked Sendable {
    static let shared = SiriShortcutJobHub()

    /// Một việc đưa cho phím tắt.
    struct Job {
        let id: String
        let text: String
        let createdAt: TimeInterval
        var claimedAt: TimeInterval?
        var waiters: [UUID: CheckedContinuation<Data, Error>] = [:]
    }

    /// Trạng thái cho thẻ cài đặt (đọc được ở mọi thread).
    struct Status: Equatable {
        var isConnected: Bool
        var lastContact: Date?
    }

    static let recentContactSeconds: TimeInterval = 8
    static let claimedJobLifetime: TimeInterval = 30
    private static let maxCancelledWaiterMemory = 64

    let queue = DispatchQueue(label: "TangCongCac.SiriShortcut")

    private var jobs: [String: Job] = [:]
    private var pendingOrder: [String] = []
    private var parkedPolls: [(id: UUID, respond: (Job?) -> Void)] = []
    private var cancelledWaiters: Set<UUID> = []
    private var lastContact: TimeInterval = 0
    private var wasConnected = false
    private var serial = 0

    private let statusLock = NSLock()
    private var statusParked = 0
    private var statusLastContact: Date?
    private var statusLatestClaim: Date?

    private init() {}

    // MARK: - Phía TTS

    func synthesize(text: String) async throws -> Data {
        let waiterID = UUID()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                queue.async { self.register(waiterID, text: text, continuation: continuation) }
            }
        } onCancel: {
            queue.async { self.cancelWaiter(waiterID) }
        }
    }

    /// Chạy trên `queue`.
    private func register(_ waiterID: UUID, text: String, continuation: CheckedContinuation<Data, Error>) {
        if cancelledWaiters.remove(waiterID) != nil {
            continuation.resume(throwing: CancellationError())
            return
        }
        let now = Self.now
        pruneExpired(now: now)
        guard isAlive(now: now) else {
            if wasConnected {
                wasConnected = false
                AppLogger.shared.log("❌ [SiriShortcut] Phím tắt mất kết nối (lần hỏi cuối \(Int(now - lastContact)) s trước)")
            }
            continuation.resume(throwing: SiriShortcutTTSError.shortcutNotRunning)
            return
        }
        if let existing = jobs.values.first(where: { $0.text == text }) {
            jobs[existing.id]?.waiters[waiterID] = continuation
            AppLogger.shared.log("🗣️ [SiriShortcut] Gộp vào lượt \(existing.id) (\(existing.claimedAt == nil ? "đang chờ" : "phím tắt đang tạo"))")
            return
        }
        serial += 1
        let id = "\(serial)-\(UUID().uuidString.prefix(4).lowercased())"
        var job = Job(id: id, text: text, createdAt: now)
        job.waiters[waiterID] = continuation
        jobs[id] = job
        pendingOrder.append(id)
        AppLogger.shared.log("🗣️ [SiriShortcut] Lượt \(id): \(text.count) ký tự, hàng chờ \(pendingOrder.count)")
        dispatchToParkedPolls()
        publishStatus()
    }

    /// Chạy trên `queue`.
    private func cancelWaiter(_ waiterID: UUID) {
        guard let id = jobs.first(where: { $0.value.waiters[waiterID] != nil })?.key,
              let continuation = jobs[id]?.waiters.removeValue(forKey: waiterID) else {
            // Huỷ tới trước lúc đăng ký (hai khối cùng queue, thứ tự không chắc) — hoặc lượt đã xong.
            if cancelledWaiters.count >= Self.maxCancelledWaiterMemory { cancelledWaiters.removeAll() }
            cancelledWaiters.insert(waiterID)
            return
        }
        continuation.resume(throwing: CancellationError())
        if let job = jobs[id], job.waiters.isEmpty, job.claimedAt == nil {
            jobs.removeValue(forKey: id)
            pendingOrder.removeAll { $0 == id }
            AppLogger.shared.log("🗣️ [SiriShortcut] Lượt \(id) huỷ trước khi phím tắt nhận")
        }
        publishStatus()
    }

    /// Máy chủ tắt (đổi trình đọc / lỗi): trả lỗi cho mọi người chờ, đóng mọi long-poll. Chạy trên `queue`.
    func failAll(_ error: Error) {
        let waiting = jobs.values.flatMap { $0.waiters.values }
        jobs.removeAll()
        pendingOrder.removeAll()
        let polls = parkedPolls
        parkedPolls.removeAll()
        waiting.forEach { $0.resume(throwing: error) }
        polls.forEach { $0.respond(nil) }
        publishStatus()
    }

    // MARK: - Phía phím tắt (gọi từ `SiriShortcutHTTPConnection`, trên `queue`)

    /// `GET /siri/next`. `respond` nhận việc (`nil` = không có việc); `pollID` để `unpark` khi kết nối đóng giữa chừng.
    func handlePoll(pollID: UUID, respond: @escaping (Job?) -> Void) {
        let now = Self.now
        noteContact(now: now)
        pruneExpired(now: now)
        if !pendingOrder.isEmpty {
            respond(claim(pendingOrder.removeFirst(), now: now))
            publishStatus()
            return
        }
        parkedPolls.append((pollID, respond))
        publishStatus()
        queue.asyncAfter(deadline: .now() + SiriShortcutTTSSettings.longPollSeconds) { [weak self] in
            guard let self, let index = self.parkedPolls.firstIndex(where: { $0.id == pollID }) else { return }
            let poll = self.parkedPolls.remove(at: index)
            self.noteContact(now: Self.now)
            poll.respond(nil)
            self.publishStatus()
        }
    }

    /// Kết nối long-poll đóng trước khi có việc (phím tắt bị dừng).
    func unpark(pollID: UUID) {
        parkedPolls.removeAll { $0.id == pollID }
        publishStatus()
    }

    /// Gửi việc cho phím tắt thất bại (kết nối chết) ⇒ đưa việc về đầu hàng.
    func sendFailed(jobID: String) {
        guard jobs[jobID] != nil else { return }
        jobs[jobID]?.claimedAt = nil
        pendingOrder.insert(jobID, at: 0)
        AppLogger.shared.log("⚠️ [SiriShortcut] Gửi lượt \(jobID) cho phím tắt lỗi ⇒ trả về hàng chờ")
        dispatchToParkedPolls()
        publishStatus()
    }

    enum AudioOutcome {
        case delivered
        case unknownJob
        case invalidAudio
    }

    /// `POST /siri/audio`.
    func handleAudio(jobID: String, data: Data) -> AudioOutcome {
        let now = Self.now
        noteContact(now: now)
        defer { publishStatus() }
        guard let job = jobs.removeValue(forKey: jobID) else {
            AppLogger.shared.log("🗣️ [SiriShortcut] Tiếng của lượt \(jobID) tới muộn (đã huỷ / đã xong) ⇒ bỏ, \(data.count) byte")
            return .unknownJob
        }
        pendingOrder.removeAll { $0 == jobID }
        guard let format = Self.audioFormat(of: data) else {
            AppLogger.shared.log("❌ [SiriShortcut] Lượt \(jobID): dữ liệu không phải âm thanh (\(data.count) byte)")
            job.waiters.values.forEach { $0.resume(throwing: SiriShortcutTTSError.invalidAudio(bytes: data.count)) }
            return .invalidAudio
        }
        let total = Int((now - job.createdAt) * 1000)
        let shortcutMs = job.claimedAt.map { Int((now - $0) * 1000) } ?? -1
        AppLogger.shared.log(
            "🗣️ [SiriShortcut] Lượt \(jobID): \(data.count) byte \(format), \(job.text.count) ký tự, tổng \(total) ms (phím tắt \(shortcutMs) ms), người chờ \(job.waiters.count)"
        )
        job.waiters.values.forEach { $0.resume(returning: data) }
        return .delivered
    }

    // MARK: - Trạng thái

    func status() -> Status {
        statusLock.lock()
        defer { statusLock.unlock() }
        let now = Date()
        let recent = statusLastContact.map { now.timeIntervalSince($0) < Self.recentContactSeconds } ?? false
        let claiming = statusLatestClaim.map { now.timeIntervalSince($0) < Self.claimedJobLifetime } ?? false
        return Status(isConnected: statusParked > 0 || recent || claiming, lastContact: statusLastContact)
    }

    private func isAlive(now: TimeInterval) -> Bool {
        if !parkedPolls.isEmpty { return true }
        if lastContact > 0, now - lastContact < Self.recentContactSeconds { return true }
        return jobs.values.contains { job in job.claimedAt.map { now - $0 < Self.claimedJobLifetime } ?? false }
    }

    private func noteContact(now: TimeInterval) {
        if !wasConnected {
            wasConnected = true
            AppLogger.shared.log("🗣️ [SiriShortcut] Phím tắt kết nối")
        }
        lastContact = now
    }

    private func claim(_ id: String, now: TimeInterval) -> Job? {
        jobs[id]?.claimedAt = now
        if let job = jobs[id] {
            AppLogger.shared.log("🗣️ [SiriShortcut] Phím tắt nhận lượt \(id) sau \(Int((now - job.createdAt) * 1000)) ms")
        }
        return jobs[id]
    }

    private func dispatchToParkedPolls() {
        let now = Self.now
        while !parkedPolls.isEmpty, !pendingOrder.isEmpty {
            let poll = parkedPolls.removeFirst()
            noteContact(now: now)
            poll.respond(claim(pendingOrder.removeFirst(), now: now))
        }
    }

    /// Bỏ việc đã nhận mà không còn ai chờ, quá `claimedJobLifetime` (phím tắt chết giữa chừng / tiếng không bao giờ về).
    private func pruneExpired(now: TimeInterval) {
        for (id, job) in jobs where job.waiters.isEmpty {
            guard let claimed = job.claimedAt, now - claimed > Self.claimedJobLifetime else { continue }
            jobs.removeValue(forKey: id)
        }
    }

    private func publishStatus() {
        let uptimeToDate = Date().addingTimeInterval(-Self.now)
        let latestClaim = jobs.values.compactMap(\.claimedAt).max()
        statusLock.lock()
        statusParked = parkedPolls.count
        statusLastContact = lastContact > 0 ? uptimeToDate.addingTimeInterval(lastContact) : nil
        statusLatestClaim = latestClaim.map { uptimeToDate.addingTimeInterval($0) }
        statusLock.unlock()
    }

    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    /// Định dạng file tiếng theo vài byte đầu: m4a / mp4 (`ftyp`), caf, wav, aiff, mp3. `nil` ⇒ không phải âm thanh.
    /// "Tạo âm thanh nói từ văn bản" của Phím tắt cho m4a; `AVAudioPlayer(data:)` của đường remote tự nhận dạng.
    static func audioFormat(of data: Data) -> String? {
        guard data.count >= 64 else { return nil }
        let bytes = [UInt8](data.prefix(12))
        func ascii(_ range: Range<Int>) -> String { String(decoding: bytes[range], as: UTF8.self) }
        if ascii(4..<8) == "ftyp" { return "m4a" }
        if ascii(0..<4) == "caff" { return "caf" }
        if ascii(0..<4) == "RIFF", ascii(8..<12) == "WAVE" { return "wav" }
        if ascii(0..<4) == "FORM" { return "aiff" }
        if ascii(0..<3) == "ID3" || (bytes[0] == 0xFF && bytes[1] & 0xE0 == 0xE0) { return "mp3" }
        return nil
    }
}
