import Foundation

/// Hạn chờ một lần chạy công cụ. Khác `AISourceDeadline`: script JS kẹt trong vòng lặp không huỷ được, nên hết hạn thì trả
/// lỗi **ngay** cho AI thay vì chờ tác vụ con kết thúc.
enum AIExtensionToolDeadline {
    static func run<T: Sendable>(seconds: Int, _ operation: @escaping @Sendable () async throws -> T) async throws -> T {
        let gate = Gate<T>()
        let work = Task.detached { try await operation() }
        let timer = Task.detached {
            try await Task.sleep(nanoseconds: UInt64(seconds) * 1_000_000_000)
            work.cancel()
            gate.finish(.failure(AISourceError("Công cụ không trả lời sau \(seconds) giây.")))
        }
        Task.detached {
            gate.finish(await work.result)
            timer.cancel()
        }
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { gate.wait($0) }
        } onCancel: {
            work.cancel()
            timer.cancel()
            gate.finish(.failure(CancellationError()))
        }
    }

    /// Kết quả đến trước thắng; các lần sau bỏ qua.
    private final class Gate<T: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var result: Result<T, Error>?
        private var continuation: CheckedContinuation<T, Error>?

        func wait(_ continuation: CheckedContinuation<T, Error>) {
            lock.lock()
            let ready = result
            if ready == nil { self.continuation = continuation }
            lock.unlock()
            if let ready { continuation.resume(with: ready) }
        }

        func finish(_ newResult: Result<T, Error>) {
            lock.lock()
            guard result == nil else {
                lock.unlock()
                return
            }
            result = newResult
            let waiting = continuation
            continuation = nil
            lock.unlock()
            waiting?.resume(with: newResult)
        }
    }
}
