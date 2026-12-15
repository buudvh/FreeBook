import Foundation

/// Đo thời gian của **một** lượt chạy script được bật đo (gán `JSExecutor.fetchTiming`; hiện chỉ "Name từ tiện ích" —
/// anh Bửu: "lấy name bằng ext bị chậm rất bất thường"). Executor khác để `fetchTiming == nil` ⇒ không ghi gì thêm.
///
/// - Mỗi `fetch` một dòng: host + path (không query — có thể chứa token), status, KB, ms, có qua browser ẩn không
///   (`+FetchBrowserFallback` — chờ tới 15 s hết giờ + 15 s browser), rồi cộng dồn để nơi gọi ghi dòng tổng.
/// - `callAsync` ghi riêng bước đồng bộ cookie WebKit trước khi chạy (`ExtensionCookieSync`, có thể nhảy main tới 2 s).
///
/// Dòng `⏱️ [<nhãn>]` là log thường (không `❌`) ⇒ chỉ có khi đã bật "Ghi log hệ thống". Ghi từ luồng JS và luồng gọi —
/// mọi trạng thái nằm sau `lock`.
final class JSFetchTimingRecorder: @unchecked Sendable {
    struct Summary {
        let fetchCount: Int
        let fetchMs: Double
        let fetchBytes: Int
        let browserCount: Int
        let cookieSyncMs: Double
    }

    let tag: String
    private let lock = NSLock()
    private var fetchCount = 0
    private var fetchMs = 0.0
    private var fetchBytes = 0
    private var browserCount = 0
    private var cookieSyncMs = 0.0

    init(tag: String) {
        self.tag = tag
    }

    /// Mili giây từ mốc `CFAbsoluteTimeGetCurrent()` tới giờ.
    static func ms(since start: CFAbsoluteTime) -> Double {
        (CFAbsoluteTimeGetCurrent() - start) * 1000
    }

    func log(_ text: String) {
        AppLogger.shared.log("⏱️ [\(tag)] \(text)")
    }

    /// Cuối `_nativeSyncFetch`: `original` = response của URLSession, `delivered` = response script nhận (sau browser ẩn).
    func recordFetch(url: String, original: [String: Any], delivered: [String: Any], bytes: Int, startedAt: Date) {
        let ms = Date().timeIntervalSince(startedAt) * 1000
        let status = delivered["status"] as? Int ?? 0
        let viaBrowser = (delivered["statusText"] as? String)?.contains("Browser ẩn") == true
            || (original["status"] as? Int ?? 0) != status
        let shownBytes = viaBrowser ? (delivered["html"] as? String)?.utf8.count ?? 0 : bytes
        lock.lock()
        fetchCount += 1
        fetchMs += ms
        fetchBytes += shownBytes
        if viaBrowser { browserCount += 1 }
        lock.unlock()
        let target = URL(string: url).map { "\($0.host ?? "")\($0.path)" } ?? "?"
        let note = viaBrowser ? " · qua browser ẩn (fetch gốc \(original["status"] as? Int ?? 0))" : ""
        log(String(format: "fetch %@ → %d · %.0f KB · %.0f ms%@", target, status, Double(shownBytes) / 1024, ms, note))
    }

    func recordCookieSync(since start: CFAbsoluteTime) {
        let ms = Self.ms(since: start)
        lock.lock()
        cookieSyncMs += ms
        lock.unlock()
        log(String(format: "Đồng bộ cookie trước khi chạy: %.0f ms", ms))
    }

    var summary: Summary {
        lock.lock()
        defer { lock.unlock() }
        return Summary(fetchCount: fetchCount, fetchMs: fetchMs, fetchBytes: fetchBytes,
                       browserCount: browserCount, cookieSyncMs: cookieSyncMs)
    }
}
