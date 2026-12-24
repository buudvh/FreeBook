import Foundation
import WebKit

/// Tải file từ trình duyệt người dùng: phản hồi khung chính không hiển thị được (epub, zip, mobi…) hoặc có
/// `Content-Disposition: attachment` ⇒ `.download`; link `download` / `shouldPerformDownload` xét ở đầu
/// `decidePolicyFor navigationAction` của store. Cả hai ngả `didBecome` giao `WKDownload` cho `downloads`
/// (`BrowserDownloadSession`); `BrowserDownloadProcessor` nghe kết quả và nhập / chia sẻ.
///
/// Selector ghi tường minh (cùng cách `WebViewLoader+NavigationResponse`) để chắc chắn WebKit gọi tới hàm trong extension.
extension BypassBrowserTabStore {
    @objc(webView:decidePolicyForNavigationResponse:decisionHandler:)
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        let canShow = navigationResponse.canShowMIMEType
        // Khung con: giữ đúng mặc định của WebKit khi delegate không cài hàm này.
        guard navigationResponse.isForMainFrame else {
            decisionHandler(canShow ? .allow : .cancel)
            return
        }
        let response = navigationResponse.response
        // Trang lỗi của máy chủ (404, 500…) không đáng tải về: giữ mặc định.
        if let status = (response as? HTTPURLResponse)?.statusCode, status >= 400 {
            decisionHandler(canShow ? .allow : .cancel)
            return
        }
        if !canShow || Self.isAttachment(response) {
            decisionHandler(.download)
            return
        }
        decisionHandler(.allow)
    }

    @objc(webView:navigationAction:didBecomeDownload:)
    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        endNavigationAsDownload(in: webView)
        downloads.attach(download, from: webView)
    }

    @objc(webView:navigationResponse:didBecomeDownload:)
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        endNavigationAsDownload(in: webView)
        downloads.attach(download, from: webView, suggestedName: navigationResponse.response.suggestedFilename)
    }

    /// Điều hướng thành lượt tải thì kết thúc bằng lỗi WebKit 102 — `clearPolicyReloadMarker` cố ý bỏ qua mã đó. Nếu điều
    /// hướng ấy là lượt huỷ + nạp lại của chính store (file nằm ở tên miền khác chính sách), mốc `policyReloadURL` kẹt lại
    /// và tab thôi áp chính sách ở các điều hướng sau ⇒ xoá ở đây.
    private func endNavigationAsDownload(in webView: WKWebView) {
        tab(for: webView)?.policyReloadURL = nil
    }

    /// `Content-Disposition: attachment; filename=…` — máy chủ yêu cầu tải về thay vì hiển thị.
    static func isAttachment(_ response: URLResponse) -> Bool {
        guard let http = response as? HTTPURLResponse,
              let value = http.value(forHTTPHeaderField: "Content-Disposition") else { return false }
        return value.trimmingCharacters(in: .whitespaces).lowercased().hasPrefix("attachment")
    }
}
