import Foundation
import WebKit

/// Các hàm của trình duyệt ẩn (`Engine.newBrowser`) sửa cho đúng hợp đồng tiện ích (đợt 2026-12-16): `block` regex thay
/// danh sách, `setUserAgent` thật, kho biến `putVariable` / `getVariable`, hẹn giờ theo lượt. Tách khỏi
/// `WebViewLoader.swift` (sát trần 400 dòng). Mọi hàm chạy trên main (block `_nativeBrowser*` đã nhảy về main).
extension WebViewLoader {
    /// Luật chặn do script tiện ích khai (`browser.block`), xét cho điều hướng trang / iframe và request bắt được.
    internal func isDynamicDomainBlocked(_ urlString: String) -> Bool {
        dynamicBlockList.matches(urlString)
    }

    /// `browser.block(patterns)`: mỗi lần gọi **thay** danh sách trước (hợp đồng); luật khớp ở `BrowserBlockList`.
    /// Không xoá khi `launch` — danh sách sống theo trình duyệt như trước.
    func block(patterns: [String]) {
        dynamicBlockList = BrowserBlockList(patterns: patterns)
    }

    /// `browser.setUserAgent(ua)`: đi qua `WebContentConfigurator` như lúc tạo ⇒ UA tiện ích tự khai thắng UA mobile /
    /// máy tính của `contentDecision`; chuỗi rỗng ⇒ về UA mặc định đó. `customUserAgent` nằm trên WKWebView nên còn
    /// hiệu lực cho mọi lần `launch` / `launchAsync` / `loadHtml` sau (không chỗ nào khác áp lại UA cho loader này).
    func setUserAgent(_ userAgent: String) {
        WebContentConfigurator.apply(contentDecision, to: webView, explicitUserAgent: userAgent)
    }

    /// Mở một lượt `launch` / `loadHtml` có hẹn giờ: gắn `completion` và cấp token mới. Hẹn giờ của lượt trước (trang đã
    /// xong sớm nhưng hẹn giờ vẫn chờ) thấy lệch token thì bỏ qua — trước đây nó chỉ kiểm `completion != nil` nên cắt
    /// ngang lượt sau trên cùng trình duyệt, trả DOM dở dang.
    func startTimedLaunch(completion: @escaping (String?) -> Void) -> Int {
        self.completion = completion
        launchToken &+= 1
        return launchToken
    }

    /// -999: điều hướng bị huỷ — thường do điều hướng mới thay (lượt `launch` / `loadHtml` mới, trang tự chuyển trang):
    /// không phải lỗi của lượt đang chờ, nên không trả `""` ngay; `didFinish` của điều hướng mới hoặc hẹn giờ sẽ trả.
    static func isSupersededNavigation(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
    }

    /// Gọi ở `didFail*` khi gặp -999. Không có điều hướng nào thay (trang gọi `window.stop()`, …) thì không có `didFinish`
    /// ⇒ trước đây trả `""` ngay, giờ kiểm lại sau 150 ms: trang đã thôi tải, vẫn đúng lượt và lượt chưa xong ⇒ trả DOM
    /// đang có, khỏi chờ hết hẹn giờ. Điều hướng mới vẫn đang tải (`isLoading` bật ngay từ lúc `load`) ⇒ để nó tự trả.
    func settleAfterCancelledNavigation() {
        let token = launchToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self, self.launchToken == token, self.completion != nil else { return }
            let loading = MainActor.assumeIsolated { self.webView.isLoading }
            guard !loading, let comp = self.completion else { return }
            self.completion = nil
            self.webView.evaluateJavaScript("document.documentElement.outerHTML") { html, _ in
                comp(html as? String ?? "")
            }
        }
    }

    /// Gọi trong `init` (main) khi `exposesPageVariables` — chỉ `Engine.newBrowser`; browser dự phòng `fetch`
    /// (`HiddenBrowserFetch`) và Legado không cài: trang của họ không thấy `_callNativeFunction`.
    /// Cài `_callNativeFunction` + handler kho biến (`WebPageVariableStore`).
    func installPageVariables() {
        pageVariables.install(into: webView.configuration.userContentController)
    }

    /// Gọi ở `cleanUp` (`browser.close`), từ luồng nào cũng được (WKWebView chỉ đụng trên main).
    func uninstallPageVariables() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { self.uninstallPageVariables() }
            return
        }
        pageVariables.uninstall(from: webView.configuration.userContentController)
    }
}
