import Foundation
import JavaScriptCore

/// Phần native nhỏ của `fetch` tách khỏi `JSExecutor.swift`: đọc `options.headers` và block `_nativeDecodeBase64`
/// (`text(charset)` / `html(charset)` của `JSFetchBootstrapScript`).
extension JSExecutor {
    /// Header của `options.headers` để gửi đi. Số / bool đổi thành chữ theo kiểu JS (`String(v)`: `1` → `"1"`,
    /// `true` → `"true"`); `null` / `undefined` / object / hàm chỉ bỏ header đó. Trước đây ép cả từ điển sang
    /// `[String: String]` ⇒ chỉ một giá trị không phải chữ là không gửi header nào.
    static func fetchHeaderFields(from headers: JSValue) -> [(name: String, value: String)] {
        guard headers.isObject, !headers.isArray,
              let keys = headers.context?.objectForKeyedSubscript("Object")?
                .invokeMethod("keys", withArguments: [headers])?
                .toArray() as? [String] else {
            return []
        }
        return keys.compactMap { key in
            guard let value = headers.objectForKeyedSubscript(key),
                  value.isString || value.isNumber || value.isBoolean,
                  let text = value.toString() else {
                return nil
            }
            return (key, text)
        }
    }

    /// `_nativeDecodeBase64(raw, charset)`: byte gốc (base64) → chữ theo bảng mã script truyền — bảng tên đầy đủ, giải
    /// lossy (`JSFetchBodyDecoder.decodeLossy`). Trước đây chỉ hiểu vài tên và sai một byte là trả `""` cả bài.
    func installFetchDecodeBridge() {
        let decodeBase64Block: @convention(block) (String, String) -> String = { base64Str, encodingName in
            guard let data = Data(base64Encoded: base64Str) else { return "" }
            return JSFetchBodyDecoder.decodeLossy(data, charsetName: encodingName)
        }
        context.setObject(decodeBase64Block, forKeyedSubscript: "_nativeDecodeBase64" as NSCopying & NSObjectProtocol)
    }
}
