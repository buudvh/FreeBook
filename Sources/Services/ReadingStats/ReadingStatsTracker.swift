import Foundation
import UIKit

/// Đếm giờ đọc (truyện chữ, truyện tranh) và giờ nghe (TTS, âm thanh) cho màn Thống kê. Không đếm phim.
///
/// Cứ `tickInterval` giây nhìn trạng thái một lần rồi cộng khoảng vừa qua vào đúng một ô: đang phát ⇒ nghe (kể cả khi
/// màn đọc đang mở), không phát mà màn đọc đang hiện và vừa có thao tác ⇒ đọc. Màn đọc báo qua `ReadingStatsProbe`.
/// App bị iOS tạm dừng thì timer đứng; khoảng hụt bị chặn ở `maximumStep` nên không cộng nhầm giờ ngủ.
@MainActor
final class ReadingStatsTracker {
    static let shared = ReadingStatsTracker()

    /// Để yên màn đọc quá mốc này thì ngừng đếm.
    static let idleLimit: TimeInterval = 120

    private static let tickInterval: TimeInterval = 10
    private static let maximumStep: TimeInterval = 20
    private static let flushInterval: TimeInterval = 60

    private struct ReadingScreen {
        let token: ObjectIdentifier
        let bookId: String
        let info: ReadingStatsMonth.BookInfo
    }

    private var screens: [ReadingScreen] = []
    private var lastActivity: TimeInterval = 0
    private var lastTick: TimeInterval = 0
    private var lastFlush: TimeInterval = 0
    private var remainder: TimeInterval = 0
    private var pending = ReadingStatsMonth()
    private var timer: Timer?

    private init() {}

    func start() {
        guard timer == nil else { return }
        lastTick = Self.now
        lastFlush = lastTick
        let timer = Timer(timeInterval: Self.tickInterval, repeats: true) { _ in
            MainActor.assumeIsolated { ReadingStatsTracker.shared.tick() }
        }
        timer.tolerance = 2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { ReadingStatsTracker.shared.flush() }
        }
    }

    // MARK: - Màn đọc báo

    func beginReading(token: ObjectIdentifier, bookId: String, info: ReadingStatsMonth.BookInfo) {
        endReading(token: token)
        guard !bookId.isEmpty else { return }
        screens.append(ReadingScreen(token: token, bookId: bookId, info: info))
        noteActivity()
    }

    func endReading(token: ObjectIdentifier) {
        screens.removeAll { $0.token == token }
    }

    func noteActivity() {
        lastActivity = Self.now
    }

    /// Ghi phần đang gom xuống đĩa ngay (vào nền, mở màn Thống kê, trước khi sao lưu).
    func flush() {
        lastFlush = Self.now
        guard !pending.days.isEmpty else { return }
        let batch = pending
        pending = ReadingStatsMonth()
        ReadingStatsStore.add(batch)
    }

    // MARK: - Đếm

    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    private func tick() {
        let now = Self.now
        let elapsed = min(max(now - lastTick, 0), Self.maximumStep) + remainder
        lastTick = now
        let seconds = Int(elapsed)
        remainder = elapsed - TimeInterval(seconds)

        if let listening = listeningBook() {
            record(bookId: listening.bookId, info: listening.info, read: 0, listen: seconds)
        } else if let screen = screens.last, now - lastActivity < Self.idleLimit,
                  UIApplication.shared.applicationState == .active {
            record(bookId: screen.bookId, info: screen.info, read: seconds, listen: 0)
        }
        if now - lastFlush >= Self.flushInterval { flush() }
    }

    private func listeningBook() -> (bookId: String, info: ReadingStatsMonth.BookInfo)? {
        let tts = TTSManager.shared
        if tts.isPlaying, !tts.playingBookId.isEmpty {
            return (tts.playingBookId, ReadingStatsMonth.BookInfo(
                title: tts.bookTitle, coverUrl: tts.playingCoverUrl, packageId: tts.extensionInfo?.packageId ?? ""
            ))
        }
        let audio = AudioMiniPlayerState.shared
        if audio.isActive, audio.isPlaying, !audio.bookId.isEmpty {
            return (audio.bookId, ReadingStatsMonth.BookInfo(
                title: audio.albumTitle, coverUrl: audio.coverUrl, packageId: AudioPlaybackSession.shared.packageId
            ))
        }
        return nil
    }

    private func record(bookId: String, info: ReadingStatsMonth.BookInfo, read: Int, listen: Int) {
        guard read + listen > 0 else { return }
        let keepsBook = info.packageId.isEmpty || ExtensionHistoryPolicy.recordsHistory(packageId: info.packageId)
        let key = keepsBook ? bookId : ReadingStatsMonth.privateBookKey
        pending.add(day: ReadingStatsSummary.dayKey(Date()), bookId: key, read: read, listen: listen)
        if keepsBook, !info.title.isEmpty { pending.books[bookId] = info }
    }
}
