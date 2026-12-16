import Foundation
import JavaScriptCore

/// Block native cho hai hàm của trình duyệt ẩn (`Engine.newBrowser`) mà trước đợt sửa theo hợp đồng
/// (2026-12-16) chỉ là vỏ JS:
/// - `_nativeBrowserSetUserAgent(id, ua)` — `browser.setUserAgent(ua)`: đặt UA cho WKWebView của trình duyệt đó, còn hiệu
///   lực cho mọi lần `launch` / `loadHtml` sau (trước đây chỉ ghi log).
/// - `_nativeBrowserGetVariable(id, tên)` — `browser.getVariable(tên)`: đọc kho biến do trang ghi bằng `putVariable`
///   (`WebPageVariableStore`). Trả JSON của giá trị, `""` khi chưa có (wrapper JS đổi thành `undefined`) — tránh phụ thuộc
///   cách JavaScriptCore đổi `nil`.
/// Tách khỏi `JSExecutor.swift` để file legacy đó không phình (baseline dòng).
extension JSExecutor {
    internal func installHiddenBrowserContractBlocks() {
        let setUserAgentBlock: @convention(block) (String, String) -> Void = { [weak self] browserId, userAgent in
            guard let self = self else { return }
            // Xếp sau mọi lệnh trước đó trên main ⇒ `launch` gọi ngay sau đã dùng UA mới.
            DispatchQueue.main.async {
                self.activeBrowsers[browserId]?.setUserAgent(userAgent)
            }
        }
        context.setObject(setUserAgentBlock, forKeyedSubscript: "_nativeBrowserSetUserAgent" as NSCopying & NSObjectProtocol)

        let getVariableBlock: @convention(block) (String, String) -> String = { [weak self] browserId, name in
            guard let self = self else { return "" }
            // Kho chỉ ghi / đọc trên main (handler WebKit chạy trên main).
            let read = { self.activeBrowsers[browserId]?.pageVariables.encodedValue(named: name) ?? "" }
            if Thread.isMainThread { return read() }
            return DispatchQueue.main.sync(execute: read)
        }
        context.setObject(getVariableBlock, forKeyedSubscript: "_nativeBrowserGetVariable" as NSCopying & NSObjectProtocol)
    }
}
