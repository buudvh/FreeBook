import Foundation
import JavaScriptCore

extension JSExecutor {
    public func callAsync(functionName: String, arguments: [Any]) async throws -> JSValue {
        try Task.checkCancellation()
        // Cookie WebKit của tên miền `source` (người dùng đăng nhập ở trình duyệt) → `fetch`/`localCookie`. Kho WebKit không
        // đổi kể từ lần chép trước ⇒ chỉ một lần khoá, không nhảy main (`JSExecutor+Cookie`, `ExtensionCookieSync`).
        let cookieSyncStartedAt = CFAbsoluteTimeGetCurrent()
        await syncSourceCookiesBeforeRun()
        fetchTiming?.recordCookieSync(since: cookieSyncStartedAt)
        try Task.checkCancellation()
        beginExecution()

        let runner = context.objectForKeyedSubscript("__safe_run_extension")
        let result: JSValue = try await withTaskCancellationHandler {
            // Lời gọi bên dưới chặn thread hiện tại tới khi JS chạy xong (kể cả `fetch`/`sleep` đồng bộ).
            let telemetry = JSExecutionTelemetry.begin()
            defer { JSExecutionTelemetry.end(telemetry, localPath: self.localPath, functionName: functionName) }
            if let runner = runner, !runner.isUndefined {
                return runner.call(withArguments: [functionName, arguments]) ?? JSValue(nullIn: self.context)
            } else {
                guard let function = self.context.objectForKeyedSubscript(functionName), !function.isUndefined else {
                    throw NSError(domain: "JSExecutor", code: -404, userInfo: [NSLocalizedDescriptionKey: "JS Function '\(functionName)' not found"])
                }
                return function.call(withArguments: arguments) ?? JSValue(nullIn: self.context)
            }
        } onCancel: {
            self.cancelCurrentExecution()
        }

        if let exception = context.exception {
            let desc = exception.toString() ?? "JS Execution Exception"
            context.exception = nil
            throw NSError(domain: "JSExecutor", code: -502, userInfo: [NSLocalizedDescriptionKey: "JS Call error: \(desc)"])
        }

        guard let thenFunc = result.objectForKeyedSubscript("then"),
              !thenFunc.isUndefined,
              thenFunc.isObject else {
            try Task.checkCancellation()
            return result
        }

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let onResolve: @convention(block) (JSValue) -> Void = { value in
                    continuation.resume(returning: value)
                }

                let onReject: @convention(block) (JSValue) -> Void = { error in
                    let desc = error.toString() ?? "JS Promise rejected"
                    continuation.resume(throwing: NSError(domain: "JSExecutor", code: -1, userInfo: [NSLocalizedDescriptionKey: desc]))
                }

                result.invokeMethod("then", withArguments: [
                    JSValue(object: onResolve, in: self.context) as Any,
                    JSValue(object: onReject, in: self.context) as Any
                ])
            }
        } onCancel: {
            self.cancelCurrentExecution()
        }
    }

    public func runAsync(scriptContent: String, functionName: String, arguments: [Any]) async throws -> JSValue {
        try prepareScript(scriptContent)
        return try await callAsync(functionName: functionName, arguments: arguments)
    }
}


