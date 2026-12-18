import Foundation
import Observation
import UIKit

/// Route **decoder Core ML** của DongLao (1.3.1383) — chỗ duy nhất quyết định một lượt
/// đọc dùng decoder Core ML hay decoder ggml trong `dtts_stream`.
///
/// Công tắc A/B `donglaoCoreMLDecoder` (`auto` mặc định / `on` / `off`, màn chọn giọng
/// DongLao). `auto`/`on` cũng chỉ chạy Core ML khi gói đã tải đủ + kiểm sha256, đã biên
/// dịch và qua tự kiểm golden (SNR ≥ 90 dB, đúng 1 partition) — chưa có gói trên kho /
/// chưa chuẩn bị xong / lỗi bất kỳ thì đọc ggml q8_0 như thường. Khác `auto`: người dùng
/// tự chọn `on` là **thử lại cưỡng bức** (gỡ dấu tắt của revision + chuẩn bị ngay).
///
/// `prepareIfNeeded` chạy nền khi tải xong model / engine khởi động / đổi công tắc: tải
/// gói (~46,4 MB) → **chỉ biên dịch khi app ở tiền cảnh** (biên dịch Core ML lúc khoá màn
/// từng làm iOS giết app — bài học VieNeu) → ghi marker `compiling-<revision>` trước khi
/// dựng session phải biên dịch thật → kiểm partition + golden → ghi
/// `verified-<revision>`, xoá marker compiling. Mở app thấy marker compiling còn sót mà
/// chưa verified (app chết giữa biên dịch, ca A13) ⇒ ghi `disabled-<revision>`, tắt route
/// cho revision đó, dùng ggml, không tự thử lại; biên dịch/tự kiểm hỏng sạch cũng tắt
/// revision đó. Đã verified + cache còn: chỉ nạp session từ cache (~0,2 s) lúc engine
/// chuẩn bị. Lỗi decode một chunk ⇒ engine chạy lại chunk bằng ggml cùng seed; lỗi cộng
/// dồn ≥ `maxFailures` ⇒ thôi Core ML tới lần mở app sau. Thiếu RAM / rời DongLao ⇒ nhả
/// session, giữ gói + cache + dấu verified.
@MainActor
@Observable
final class DongLaoCoreMLRoute {
    static let shared = DongLaoCoreMLRoute()
    static let maxFailures = 3
    /// Khoá UserDefaults của công tắc A/B: `auto` / `on` / `off`.
    static let modeDefaultsKey = "donglaoCoreMLDecoder"

    enum Mode: String, CaseIterable {
        case auto
        case on
        case off

        var label: String {
            switch self {
            case .auto: return "Tự động"
            case .on: return "Bật"
            case .off: return "Tắt"
            }
        }
    }

    /// Trạng thái dùng chung mọi luồng (decoder đã nạp, đếm lỗi, đang chuẩn bị) — engine
    /// đọc ở luồng tổng hợp, chuẩn bị ghi ở nền, UI đọc ở main.
    private final class StateBox: @unchecked Sendable {
        private let lock = NSLock()
        private var decoder: DongLaoCoreMLDecoder?
        private var failures = 0
        private var preparing = false

        func install(_ newDecoder: DongLaoCoreMLDecoder) {
            lock.lock()
            decoder = newDecoder
            failures = 0
            lock.unlock()
        }

        func usableDecoder(maxFailures: Int) -> DongLaoCoreMLDecoder? {
            lock.lock()
            defer { lock.unlock() }
            return failures < maxFailures ? decoder : nil
        }

        var hasDecoder: Bool {
            lock.lock()
            defer { lock.unlock() }
            return decoder != nil
        }

        var failureCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return failures
        }

        func recordFailure() -> Int {
            lock.lock()
            failures += 1
            let count = failures
            lock.unlock()
            return count
        }

        @discardableResult
        func releaseDecoder() -> Bool {
            lock.lock()
            let had = decoder != nil
            decoder = nil
            lock.unlock()
            return had
        }

        var isPreparing: Bool {
            get {
                lock.lock()
                defer { lock.unlock() }
                return preparing
            }
            set {
                lock.lock()
                preparing = newValue
                lock.unlock()
            }
        }
    }

    nonisolated private static let box = StateBox()

    private(set) var statusLine = ""
    private(set) var isPreparing = false
    /// Lượt tự chuẩn bị trong tiến trình này đã lỗi (vd gói chưa có trên kho, 404) ⇒
    /// không tự thử lại tới lần mở app sau; chọn `on` thì thử lại ngay.
    @ObservationIgnored private var autoPrepareFailed = false
    @ObservationIgnored private var memoryObserver: NSObjectProtocol?

    private init() {
        memoryObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: nil
        ) { _ in
            DongLaoCoreMLRoute.releaseSession(reason: "máy báo thiếu RAM")
        }
        refreshStatus()
    }

    nonisolated static var currentMode: Mode {
        Mode(rawValue: UserDefaults.standard.string(forKey: modeDefaultsKey) ?? "") ?? .auto
    }

    // MARK: - Đường đọc (mọi luồng)

    /// Decoder cho một lượt tổng hợp; `nil` ⇒ ggml như thường.
    nonisolated static func decoderForSynthesis() -> DongLaoCoreMLDecoder? {
        guard currentMode != .off else { return nil }
        return box.usableDecoder(maxFailures: maxFailures)
    }

    /// Lượt đọc sắp tới có chạy Core ML không — cho khoá tổng hợp (tiếng Core ML lệch
    /// ggml ở mức f16, đệm tiếng hai route không được dùng lẫn khi đo A/B).
    nonisolated static func willUseCoreML() -> Bool {
        guard currentMode != .off, box.failureCount < maxFailures else { return false }
        if box.hasDecoder { return true }
        guard let package = try? DongLaoCoreMLPackage() else { return false }
        return package.disabledReason == nil
            && !package.hasCompilingMarker
            && package.isComplete
            && package.verifiedMarker != nil
            && package.compiledEntryCount >= 1
    }

    nonisolated static var synthesisKeyComponent: String {
        willUseCoreML() ? "coreml" : "ggml"
    }

    /// Nạp session từ cache nếu đã verified (không biên dịch, không tự kiểm lại) — engine
    /// gọi lúc chuẩn bị, ngoài lượt đọc. Chưa verified / đang chuẩn bị / đã nạp ⇒ bỏ qua;
    /// việc tải + biên dịch + tự kiểm là của `prepareIfNeeded` ở nền.
    nonisolated static func loadSessionIfVerified() {
        guard currentMode != .off, !box.hasDecoder, !box.isPreparing,
              box.failureCount < maxFailures,
              let package = try? DongLaoCoreMLPackage(),
              package.disabledReason == nil, !package.hasCompilingMarker,
              package.isComplete, package.verifiedMarker != nil,
              package.compiledEntryCount >= 1 else { return }
        let decoder = DongLaoCoreMLDecoder()
        do {
            let started = ProcessInfo.processInfo.systemUptime
            try decoder.prepare(package: package)
            box.install(decoder)
            let ms = (ProcessInfo.processInfo.systemUptime - started) * 1_000
            AppLogger.shared.log(String(
                format: "🗣️ [DongLaoCoreML] Nạp session từ cache %.0f ms — trình đọc dùng Core ML", ms
            ))
            Task { @MainActor in shared.refreshStatus() }
        } catch {
            recordFailure(reason: "nạp session từ cache lỗi: \(error.localizedDescription)")
        }
    }

    /// Ghi một lỗi Core ML lúc đọc; đủ `maxFailures` ⇒ tắt tới lần mở app sau.
    nonisolated static func recordFailure(reason: String) {
        let count = box.recordFailure()
        if count >= maxFailures {
            AppLogger.shared.log(
                "❌ [DongLaoCoreML] Lỗi \(count) lần (\(reason)) — dùng ggml tới lần mở app sau"
            )
        } else {
            AppLogger.shared.log("❌ [DongLaoCoreML] Lỗi lần \(count): \(reason) — chunk này lui ggml")
        }
        Task { @MainActor in shared.refreshStatus() }
    }

    /// Nhả session (thiếu RAM / rời DongLao / tắt công tắc / xoá model). Gói + cache +
    /// dấu verified giữ nguyên, lượt sau nạp lại từ cache.
    nonisolated static func releaseSession(reason: String) {
        if box.releaseDecoder() {
            AppLogger.shared.log("🗣️ [DongLaoCoreML] Nhả session Core ML: \(reason)")
            Task { @MainActor in shared.refreshStatus() }
        }
    }

    // MARK: - Chuẩn bị ở nền (main)

    /// Người dùng đổi công tắc A/B ở màn chọn giọng (đã ghi UserDefaults trước khi gọi).
    func modeChanged() {
        switch Self.currentMode {
        case .off:
            Self.releaseSession(reason: "công tắc Tắt")
            refreshStatus()
        case .on:
            prepareIfNeeded(reason: "công tắc Bật", force: true)
        case .auto:
            prepareIfNeeded(reason: "công tắc Tự động")
        }
    }

    /// Tải gói → biên dịch (tiền cảnh) → tự kiểm golden → gắn decoder. Đã sẵn sàng /
    /// đang chạy / đã lỗi lượt này (không `force`) / revision đã tắt ⇒ không làm gì.
    func prepareIfNeeded(reason: String, force: Bool = false) {
        refreshStatus()
        guard Self.currentMode != .off, DongLaoModelStore.isInstalled, !isPreparing else {
            return
        }
        if Self.box.hasDecoder, Self.box.failureCount < Self.maxFailures { return }
        guard force || !autoPrepareFailed else { return }
        guard let package = try? DongLaoCoreMLPackage() else { return }
        // Marker compiling còn sót: app đã chết giữa biên dịch lần trước (ca A13) ⇒ tắt
        // revision này, không thử lại. Đã verified mà marker còn (chết sau khi ghi
        // verified, trước khi xoá marker) thì tin verified, dọn marker.
        if package.hasCompilingMarker {
            if package.verifiedMarker != nil {
                package.removeCompilingMarker()
            } else {
                package.writeDisabledMarker(
                    reason: "app dừng giữa lúc biên dịch Core ML — đã tắt cho bản gói này"
                )
                package.removeCompilingMarker()
                package.deleteCache()
                AppLogger.shared.log(
                    "❌ [DongLaoCoreML] Marker compiling còn sót — tắt Core ML cho revision "
                        + "\(DongLaoCoreMLPackage.revision.prefix(8)), dùng ggml"
                )
                refreshStatus()
                return
            }
        }
        if let disabled = package.disabledReason {
            guard force else { refreshStatus(); return }
            package.removeDisabledMarker()
            AppLogger.shared.log("🗣️ [DongLaoCoreML] Bật lại cưỡng bức sau khi đã tắt: \(disabled)")
        }
        isPreparing = true
        Self.box.isPreparing = true
        statusLine = "Đang kiểm / tải gói decoder Core ML…"
        AppLogger.shared.log("🗣️ [DongLaoCoreML] Chuẩn bị decoder Core ML (\(reason))")
        Task { [weak self] in
            var failure: String?
            do {
                try await package.download { [weak self] name, done, total in
                    Task { @MainActor [weak self] in
                        guard let self, self.isPreparing, total > 0 else { return }
                        let percent = Int((Double(done) / Double(total) * 100).rounded())
                        self.statusLine = "Đang tải gói decoder Core ML: \(name) · \(percent)%"
                    }
                }
                // Biên dịch / nạp session chỉ khi app ở tiền cảnh: khoá màn / đọc nền mà
                // biên dịch Core ML từng làm iOS giết app (cpu_resource_fatal, VieNeu).
                // Gói đã tải xong giữ nguyên, lần mở app / đọc sau chuẩn bị tiếp.
                guard UIApplication.shared.applicationState == .active else {
                    AppLogger.shared.log(
                        "🗣️ [DongLaoCoreML] Gói đã tải, app không ở tiền cảnh — hoãn biên dịch"
                    )
                    self?.finishPrepare(failure: nil, deferred: true)
                    return
                }
                self?.statusLine = "Đang biên dịch + tự kiểm decoder Core ML…"
                let decoder = try await Task.detached(priority: .userInitiated) {
                    try Self.compileOrLoad(package: package)
                }.value
                Self.box.install(decoder)
            } catch {
                failure = error.localizedDescription
            }
            self?.finishPrepare(failure: failure, deferred: false)
        }
    }

    private func finishPrepare(failure: String?, deferred: Bool) {
        isPreparing = false
        Self.box.isPreparing = false
        if let failure {
            autoPrepareFailed = true
            AppLogger.shared.log(
                "❌ [DongLaoCoreML] Chuẩn bị lỗi: \(failure) — đọc ggml như thường"
            )
        }
        refreshStatus()
        if deferred {
            statusLine = "Đã tải gói decoder — mở app để biên dịch + tự kiểm."
        }
    }

    /// Dựng session; phải biên dịch thật (chưa verified / cache trống) thì ghi marker
    /// compiling trước, kiểm partition + golden, ghi verified rồi xoá marker. Hỏng ở
    /// bước biên dịch/tự kiểm ⇒ tắt revision này (marker disabled), xoá cache dở.
    nonisolated private static func compileOrLoad(
        package: DongLaoCoreMLPackage
    ) throws -> DongLaoCoreMLDecoder {
        let decoder = DongLaoCoreMLDecoder()
        let needsCompile = package.verifiedMarker == nil || package.compiledEntryCount == 0
        if needsCompile { try package.writeCompilingMarker() }
        do {
            let started = ProcessInfo.processInfo.systemUptime
            try decoder.prepare(package: package)
            let entries = package.compiledEntryCount
            let seconds = ProcessInfo.processInfo.systemUptime - started
            if entries > 1 {
                throw DongLaoCoreMLDecoder.Failure.failure(
                    "graph bị cắt \(entries) partition Core ML (chờ đúng 1)"
                )
            }
            if needsCompile {
                let snr = try decoder.goldenSNRdB(package: package)
                guard snr >= DongLaoCoreMLDecoder.goldenSNRThresholdDB else {
                    throw DongLaoCoreMLDecoder.Failure.failure(String(
                        format: "tự kiểm golden SNR %.1f dB < %.0f dB",
                        snr, DongLaoCoreMLDecoder.goldenSNRThresholdDB
                    ))
                }
                try package.writeVerifiedMarker(goldenSNRdB: snr, compiledEntries: entries)
                package.removeCompilingMarker()
                AppLogger.shared.log(String(
                    format: "🗣️ [DongLaoCoreML] Biên dịch + tự kiểm xong %.1f s, "
                        + "partition=%ld, golden SNR %.1f dB — trình đọc dùng Core ML",
                    seconds, entries, snr
                ))
            } else {
                AppLogger.shared.log(String(
                    format: "🗣️ [DongLaoCoreML] Nạp session từ cache %.1f s, partition=%ld",
                    seconds, entries
                ))
            }
            return decoder
        } catch {
            decoder.release()
            if needsCompile {
                package.removeCompilingMarker()
                package.deleteCache()
                package.writeDisabledMarker(
                    reason: "chuẩn bị Core ML hỏng: \(error.localizedDescription)"
                )
            }
            throw error
        }
    }

    // MARK: - Trạng thái cho UI

    func refreshStatus() {
        guard !isPreparing else { return }
        statusLine = Self.statusText()
    }

    private static func statusText() -> String {
        switch currentMode {
        case .off:
            return "Đang tắt — decoder ggml."
        case .auto, .on:
            break
        }
        guard DongLaoModelStore.isInstalled else {
            return "Tải model DongLao trước — gói decoder Core ML (~46,4 MB) tải kèm sau."
        }
        guard let package = try? DongLaoCoreMLPackage() else {
            return "Không mở được thư mục gói Core ML — đọc ggml."
        }
        if let disabled = package.disabledReason {
            return "Đã tắt cho bản gói này: \(disabled). Chọn Bật để thử lại."
        }
        if box.failureCount >= maxFailures {
            return "Core ML lỗi \(box.failureCount) lần — dùng ggml tới lần mở app sau."
        }
        if box.hasDecoder {
            return "Sẵn sàng — đang dùng decoder Core ML (đã qua tự kiểm)."
        }
        if package.verifiedMarker != nil, package.isComplete {
            return "Đã qua tự kiểm — nạp decoder Core ML khi đọc DongLao."
        }
        if package.isComplete {
            return "Đã tải gói decoder — biên dịch + tự kiểm khi mở app."
        }
        return "Chưa tải gói decoder (~46,4 MB) — tự tải khi đọc DongLao, chưa có thì ggml."
    }
}
