import Foundation
import Network
import UIKit

/// Máy chủ HTTP **chỉ nghe 127.0.0.1** cho phím tắt "Siri giọng hay" (2026-12-13; khuôn `VideoOfflineHTTPServer`).
///
/// Khác máy chủ phim offline: cổng **cố định** (`SiriShortcutTTSSettings.port`, mặc định 41873 — dưới dải cổng tạm của
/// iOS) vì URL nằm sẵn trong phím tắt; mã bí mật cố định (`SiriShortcutTTSSettings.token`) thay cho token mỗi lần bật.
/// Bật khi trình đọc là "Siri giọng hay" (`TTSManager.syncSiriShortcutServer`, gọi ở mỗi lần nạp tham số theo tool), tắt
/// khi đổi trình đọc khác. Listener lỗi (cổng bị chiếm, app bị treo nền) ⇒ thử bật lại sau 1 → 2 → … → 30 s; app trở lại
/// tiền cảnh mà listener chưa sẵn sàng ⇒ bật lại ngay. Không bao giờ tự tắt một listener đang chạy tốt (phím tắt đang
/// long-poll sẽ bị đứt và dừng hẳn).
///
/// Phần đọc request ở `SiriShortcutHTTPConnection`; hàng việc ở `SiriShortcutJobHub` (chung `queue`).
final class SiriShortcutHTTPServer: @unchecked Sendable {
    static let shared = SiriShortcutHTTPServer()

    /// Trạng thái máy chủ cho thẻ cài đặt.
    struct Status: Equatable {
        var isListening: Bool
        var port: UInt16
        var lastError: String?
    }

    private static let maxRetryDelay: TimeInterval = 30

    private let hub = SiriShortcutJobHub.shared
    private var queue: DispatchQueue { hub.queue }
    private var listener: NWListener?
    private var listenerPort: UInt16 = 0
    private var isReady = false
    private var enabled = false
    private var retryDelay: TimeInterval = 1
    private var retryScheduled = false
    private var connections: [ObjectIdentifier: NWConnection] = [:]
    private var foregroundObserver: NSObjectProtocol?

    private let statusLock = NSLock()
    private var statusSnapshot = Status(isListening: false, port: SiriShortcutTTSSettings.port, lastError: nil)

    private init() {}

    func status() -> Status {
        statusLock.lock()
        defer { statusLock.unlock() }
        return statusSnapshot
    }

    /// Bật / tắt theo trình đọc đang chọn. Gọi lại nhiều lần vô hại.
    func setEnabled(_ on: Bool) {
        queue.async {
            guard on != self.enabled else {
                if on, self.listener == nil { self.startListener() }
                return
            }
            self.enabled = on
            if on {
                self.observeForeground()
                self.retryDelay = 1
                self.startListener()
            } else {
                self.teardown(reason: "đổi trình đọc", failJobs: true)
            }
        }
    }

    /// Đổi cổng ở Cài đặt TTS ⇒ dựng lại listener ở cổng mới (phím tắt cũ phải sửa URL).
    func restartForPortChange() {
        queue.async {
            guard self.enabled else { return }
            self.teardown(reason: "đổi cổng", failJobs: true)
            self.retryDelay = 1
            self.startListener()
        }
    }

    // MARK: - Vòng đời listener (trên `queue`)

    private func startListener() {
        guard enabled, listener == nil else { return }
        let port = SiriShortcutTTSSettings.port
        let parameters = NWParameters.tcp
        parameters.requiredInterfaceType = .loopback
        parameters.acceptLocalOnly = true
        parameters.allowLocalEndpointReuse = true
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { return }
        parameters.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv4(.loopback), port: nwPort)
        let newListener: NWListener
        do {
            newListener = try NWListener(using: parameters)
        } catch {
            fail(reason: "Không tạo được listener 127.0.0.1:\(port): \(error.localizedDescription)")
            return
        }
        listener = newListener
        listenerPort = port
        isReady = false
        newListener.stateUpdateHandler = { [weak self, weak newListener] state in
            guard let self, let newListener else { return }
            self.handle(state: state, of: newListener)
        }
        newListener.newConnectionHandler = { [weak self] connection in
            self?.accept(connection)
        }
        newListener.start(queue: queue)
    }

    private func handle(state: NWListener.State, of source: NWListener) {
        guard source === listener else { return }
        switch state {
        case .ready:
            isReady = true
            retryDelay = 1
            AppLogger.shared.log("🗣️ [SiriShortcut] Máy chủ đang nghe 127.0.0.1:\(listenerPort)")
            publish(lastError: nil)
        case .failed(let error):
            fail(reason: "Máy chủ 127.0.0.1:\(listenerPort) lỗi: \(error.localizedDescription)")
        case .cancelled:
            if listener === source { teardown(reason: "bị huỷ", failJobs: true) }
        default:
            break
        }
    }

    private func fail(reason: String) {
        AppLogger.shared.log("❌ [SiriShortcut] \(reason)")
        teardown(reason: "lỗi", failJobs: true)
        publish(lastError: reason)
        scheduleRetry()
    }

    private func scheduleRetry() {
        guard enabled, !retryScheduled else { return }
        retryScheduled = true
        let delay = retryDelay
        retryDelay = min(retryDelay * 2, Self.maxRetryDelay)
        queue.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self else { return }
            self.retryScheduled = false
            self.startListener()
        }
    }

    /// Idempotent.
    private func teardown(reason: String, failJobs: Bool) {
        let current = listener
        listener = nil
        isReady = false
        current?.stateUpdateHandler = nil
        current?.newConnectionHandler = nil
        current?.cancel()
        connections.values.forEach { $0.cancel() }
        connections.removeAll()
        if failJobs { hub.failAll(SiriShortcutTTSError.serverUnavailable) }
        if current != nil {
            AppLogger.shared.log("🗣️ [SiriShortcut] Tắt máy chủ (\(reason))")
        }
        publish(lastError: nil)
    }

    private func observeForeground() {
        guard foregroundObserver == nil else { return }
        foregroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification, object: nil, queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            self.queue.async {
                guard self.enabled, !self.isReady else { return }
                AppLogger.shared.log("🗣️ [SiriShortcut] Trở lại tiền cảnh, máy chủ chưa sẵn sàng ⇒ bật lại")
                self.teardown(reason: "bật lại", failJobs: false)
                self.retryDelay = 1
                self.startListener()
            }
        }
    }

    private func publish(lastError: String?) {
        let snapshot = Status(isListening: isReady, port: listener == nil ? SiriShortcutTTSSettings.port : listenerPort, lastError: lastError)
        statusLock.lock()
        statusSnapshot = snapshot
        statusLock.unlock()
    }

    // MARK: - Kết nối (trên `queue`)

    private func accept(_ connection: NWConnection) {
        let id = ObjectIdentifier(connection)
        connections[id] = connection
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled:
                self?.connections.removeValue(forKey: id)
            default:
                break
            }
        }
        connection.start(queue: queue)
        SiriShortcutHTTPConnection(connection: connection, hub: hub).start()
    }
}
