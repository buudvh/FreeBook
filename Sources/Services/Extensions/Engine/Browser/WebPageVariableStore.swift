import Foundation
import WebKit

/// Kho biến của trình duyệt ẩn (`Engine.newBrowser`): `browser.getVariable(tên)` đọc ở đây.
///
/// Hợp đồng tiện ích: `getVariable` **không** đọc biến toàn cục của trang mà đọc kho do code chạy qua `callJs` ghi bằng
/// `_callNativeFunction(JSON.stringify(['putVariable', tên, giá trị]))` (closure tạo trong callJs — vd `XMLHttpRequest` bị
/// hook — gọi muộn hơn vẫn ghi được). Kho xoá mỗi lần `launch` / `launchAsync` / `loadHtml`. Trước đợt sửa 2026-12-16
/// `getVariable(x)` = `callJs(x, 0)` và trang không có `_callNativeFunction`.
///
/// Gắn: một `WKUserScript` ở content world `.page` (cùng world với `evaluateJavaScript` của `callJs`), `atDocumentStart`,
/// chỉ khung chính, định nghĩa `window._callNativeFunction` gửi sang handler `fbPageVariable`. `WKUserContentController`
/// giữ handler bằng tham chiếu mạnh; kho không trỏ ngược về `WebViewLoader` nên không có vòng giữ. Mọi hàm chạy trên main.
final class WebPageVariableStore: NSObject, WKScriptMessageHandler {
    static let handlerName = "fbPageVariable"

    /// JSON của giá trị theo tên biến (giữ được chuỗi, số, bool, object, null).
    private var values: [String: String] = [:]

    func install(into controller: WKUserContentController) {
        // Thêm trùng tên handler là WebKit ném exception ⇒ gỡ trước cho chắc.
        controller.removeScriptMessageHandler(forName: Self.handlerName, contentWorld: .page)
        controller.add(self, contentWorld: .page, name: Self.handlerName)
        controller.addUserScript(
            WKUserScript(source: Self.bridgeSource, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page)
        )
    }

    func uninstall(from controller: WKUserContentController) {
        controller.removeScriptMessageHandler(forName: Self.handlerName, contentWorld: .page)
    }

    func removeAll() {
        values.removeAll()
    }

    /// JSON của giá trị đã ghi, `""` khi chưa có (JSON hợp lệ không bao giờ rỗng).
    func encodedValue(named name: String) -> String {
        values[name] ?? ""
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == Self.handlerName, message.frameInfo.isMainFrame else { return }
        guard let text = message.body as? String,
              let data = text.data(using: .utf8),
              let call = (try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])) as? [Any],
              let command = call.first as? String else {
            AppLogger.shared.log("❌ [Engine.Browser] _callNativeFunction: tham số không phải JSON mảng [lệnh, …] ⇒ bỏ qua")
            return
        }
        guard command == "putVariable" else {
            AppLogger.shared.log("❌ [Engine.Browser] _callNativeFunction: lệnh \"\(command.prefix(40))\" chưa hỗ trợ ⇒ bỏ qua")
            return
        }
        let rawName: Any? = call.count > 1 ? call[1] : nil
        guard let name = (rawName as? String) ?? (rawName as? NSNumber)?.stringValue else {
            AppLogger.shared.log("❌ [Engine.Browser] putVariable: thiếu tên biến ⇒ bỏ qua")
            return
        }
        // Thiếu giá trị ⇒ null (như `JSON.stringify` đổi `undefined` trong mảng). Không log giá trị (có thể là token).
        let value: Any = call.count > 2 ? call[2] : NSNull()
        guard let encoded = try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed]),
              let json = String(data: encoded, encoding: .utf8) else {
            AppLogger.shared.log("❌ [Engine.Browser] putVariable(\(name.prefix(60))): giá trị không ghi được ra JSON ⇒ bỏ qua")
            return
        }
        values[name] = json
    }

    /// Bắt tham chiếu handler + `JSON.stringify` ngay lúc đầu trang (trang đổi `window.webkit` / `JSON` sau vẫn chạy).
    /// Tham số không phải chuỗi thì tự stringify (hợp đồng yêu cầu chuỗi JSON). Không enumerable, script của trang không
    /// ghi đè / xoá được (`writable` / `configurable` = false).
    private static let bridgeSource = """
    (function () {
        var handlers = window.webkit && window.webkit.messageHandlers;
        var bridge = handlers && handlers.\(handlerName);
        if (!bridge || typeof window._callNativeFunction === "function") { return; }
        var stringify = JSON.stringify;
        var callNative = function (message) {
            try {
                bridge.postMessage(typeof message === "string" ? message : stringify(message));
            } catch (e) {}
        };
        try {
            Object.defineProperty(window, "_callNativeFunction", {
                value: callNative, enumerable: false, configurable: false, writable: false
            });
        } catch (e) {}
    })();
    """
}
