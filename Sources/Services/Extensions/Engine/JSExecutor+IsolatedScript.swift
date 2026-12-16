import Foundation
import JavaScriptCore

/// `Script.execute(sourceCode, functionName, input)` theo hợp đồng: mã nguồn chạy trong **engine riêng** — một
/// `JSContext` mới (cùng `JSVirtualMachine`, global riêng), không có helper lõi (`fetch`, `Html`, `Response`…) — rồi gọi
/// hàm `functionName` với các tham số sau nó và trả kết quả về.
///
/// Trước đây `eval` thẳng trong context của tiện ích ⇒ code khai `const` / `let` / `class` ở đầu thì không gọi được
/// hàm, `this` sai và đè biến toàn cục của tiện ích. Nhánh tên file (`Script.execute("gen.js", "execute")`) vẫn nạp
/// bằng `load` vào context của tiện ích như cũ — nằm ở `JSScriptHttpBootstrapScript`, không qua đây.
///
/// **Tương thích**: mã nguồn cào từ trang (vd `fuzzySign` của wikidich) có thể dùng `atob` / `btoa` / `console` / biến
/// của tiện ích mà engine riêng không có. Engine riêng ném `ReferenceError` hoặc không thấy hàm ⇒ log `⚠️` rồi báo
/// wrapper JS chạy lại kiểu cũ (`eval` trong context tiện ích). Lỗi khác ⇒ log `❌` kèm dòng / cột / stack, báo trace
/// debug (`emitDebugException`) rồi ném như cũ.
///
/// Tham số và kết quả đi qua dạng dữ liệu (`toObject()` rồi dựng lại trong context đích): chữ / số / bool / mảng /
/// object giữ nguyên, hàm thì mất — mảng trả về là `Array` của tiện ích (`instanceof Array` đúng).
extension JSExecutor {
    /// Tên hàm: định danh hoặc đường chấm (`a.b.c`) — không nhận biểu thức tuỳ ý (tên được ghép vào mã để tra).
    private static let isolatedFunctionNamePattern = try? NSRegularExpression(
        pattern: #"^[A-Za-z_$][A-Za-z0-9_$]*(\.[A-Za-z_$][A-Za-z0-9_$]*)*$"#
    )

    /// `_nativeScriptExecute(source, functionName, args)` → `{ value }` khi chạy được; `{ retryInExtensionContext: true }`
    /// khi engine riêng thiếu biến / hàm (wrapper chạy lại kiểu cũ); `{ error, logged: true }` khi lỗi khác (wrapper ném
    /// `Error(error)` — giữ kiểu ném lỗi của bản cũ); `undefined` khi executor đã giải phóng.
    func installIsolatedScriptBridge() {
        let block: @convention(block) (String, String, JSValue) -> JSValue? = { [weak self] source, functionName, args in
            guard let self else { return nil }
            let caller: JSContext = JSContext.current() ?? self.context
            return self.runIsolatedScript(source: source, functionName: functionName, args: args, caller: caller)
        }
        context.setObject(block, forKeyedSubscript: "_nativeScriptExecute" as NSCopying & NSObjectProtocol)
    }

    private func runIsolatedScript(source: String, functionName: String, args: JSValue, caller: JSContext) -> JSValue {
        let outcome: JSValue = JSValue(newObjectIn: caller)
        let name = functionName.trimmingCharacters(in: .whitespacesAndNewlines)
        let nameRange = NSRange(location: 0, length: (name as NSString).length)
        guard Self.isolatedFunctionNamePattern?.firstMatch(in: name, range: nameRange) != nil else {
            return Self.errorOutcome(outcome, message: "Tên hàm '\(functionName)' không hợp lệ")
        }
        let isolated: JSContext = JSContext(virtualMachine: caller.virtualMachine)
        isolated.evaluateScript(source)
        if let exception = Self.takeException(of: isolated) { return failed(outcome, exception: exception) }

        // Tra bằng biểu thức chứ không qua thuộc tính của global ⇒ hàm khai bằng `const` / `let` / `class` cũng thấy.
        let kind = isolated.evaluateScript("typeof \(name)")?.toString()
        if let exception = Self.takeException(of: isolated) { return failed(outcome, exception: exception) }
        guard kind == "function" else {
            // Bản cũ tra hàm trong context tiện ích ⇒ có thể thấy hàm mà engine riêng không có.
            return Self.retryInExtensionContext(outcome, missing: name)
        }

        let arguments = Self.copiedArguments(args, into: isolated)
        let returned: JSValue?
        if let dot = name.lastIndex(of: ".") {
            // `a.b.fn` ⇒ gọi như phương thức để `this` là `a.b`.
            let owner = isolated.evaluateScript(String(name[..<dot]))
            returned = owner?.invokeMethod(String(name[name.index(after: dot)...]), withArguments: arguments)
        } else {
            returned = isolated.evaluateScript(name)?.call(withArguments: arguments)
        }
        if let exception = Self.takeException(of: isolated) { return failed(outcome, exception: exception) }

        if let returned, !returned.isUndefined {
            outcome.setValue(Self.copied(returned, into: caller), forProperty: "value")
        }
        return outcome
    }

    /// Lỗi JS của engine riêng: `ReferenceError` ⇒ chạy lại kiểu cũ; lỗi khác ⇒ log `❌` + dòng / cột / stack, báo trace
    /// debug, trả `{ error, logged }`.
    private func failed(_ outcome: JSValue, exception: JSValue) -> JSValue {
        let message = exception.toString() ?? "Lỗi JS không rõ"
        if exception.objectForKeyedSubscript("name")?.toString() == "ReferenceError" {
            let marker = "Can't find variable: "
            let missing = message.range(of: marker).map { String(message[$0.upperBound...]) } ?? message
            return Self.retryInExtensionContext(outcome, missing: missing)
        }
        let line = exception.objectForKeyedSubscript("line")?.toString()
        let column = exception.objectForKeyedSubscript("column")?.toString()
        let stack = exception.objectForKeyedSubscript("stack")?.toString()
        AppLogger.shared.log("❌ [Script.execute] Lỗi trong engine riêng: \(message) (dòng \(line ?? "?"), cột \(column ?? "?"))")
        if let stack, !stack.isEmpty, stack != "undefined" {
            AppLogger.shared.log("🥞 [Script.execute] Stack: \(stack)")
        }
        emitDebugException(description: message, line: line, column: column, stack: stack)
        return Self.errorOutcome(outcome, message: message, logs: false)
    }

    /// `{ error, logged: true }` — `logged` để wrapper JS không ghi lại dòng `❌` lần nữa.
    private static func errorOutcome(_ outcome: JSValue, message: String, logs: Bool = true) -> JSValue {
        if logs {
            AppLogger.shared.log("❌ [Script.execute] \(message)")
        }
        outcome.setValue(message, forProperty: "error")
        outcome.setValue(true, forProperty: "logged")
        return outcome
    }

    private static func retryInExtensionContext(_ outcome: JSValue, missing: String) -> JSValue {
        AppLogger.shared.log("⚠️ [Script.execute] thiếu \(missing) trong engine riêng ⇒ chạy lại kiểu cũ")
        outcome.setValue(true, forProperty: "retryInExtensionContext")
        return outcome
    }

    /// Mảng tham số của context gọi → từng giá trị dựng lại trong context đích.
    private static func copiedArguments(_ args: JSValue, into target: JSContext) -> [Any] {
        guard args.isArray else { return [] }
        let count = Int(args.forProperty("length")?.toInt32() ?? 0)
        return (0..<count).map { index in
            copied(args.atIndex(index), into: target) as Any
        }
    }

    /// Dựng lại một giá trị trong `target` theo dạng dữ liệu; `undefined` giữ `undefined`.
    private static func copied(_ value: JSValue?, into target: JSContext) -> JSValue {
        guard let value, !value.isUndefined else { return JSValue(undefinedIn: target) }
        if value.isNull { return JSValue(nullIn: target) }
        return JSValue(object: value.toObject(), in: target)
    }

    /// Lỗi của context riêng (handler mặc định của `JSContext` cất vào `exception`), rồi xoá.
    private static func takeException(of isolated: JSContext) -> JSValue? {
        guard let exception = isolated.exception else { return nil }
        isolated.exception = nil
        return exception
    }
}
