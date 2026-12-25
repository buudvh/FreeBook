import Foundation

/// Hạn chờ một lần gọi tiện ích: nguồn treo thì AI báo lỗi thay vì đứng im.
enum AISourceDeadline {
    static func run<T>(seconds: UInt64, _ operation: @escaping @Sendable () async throws -> T) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask { try await operation() }
            group.addTask {
                try await Task.sleep(nanoseconds: seconds * 1_000_000_000)
                throw AISourceError("Nguồn không trả lời sau \(seconds) giây.")
            }
            defer { group.cancelAll() }
            guard let value = try await group.next() else { throw CancellationError() }
            return value
        }
    }
}
