import SwiftUI
import WebKit

/// Khung phát nội dung nhúng tại chỗ (YouTube, Vimeo…) — chỉ dựng **sau khi** người dùng chạm thẻ embed (WKWebView nặng,
/// danh sách bài nhiều embed không dựng sẵn). Phát trong khung (`allowsInlineMediaPlayback`), không tự phát tiếng.
struct RichEmbedPlayerView: UIViewRepresentable {
    let url: String

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        if let target = URL(string: url) {
            webView.load(URLRequest(url: target))
        }
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    static func dismantleUIView(_ webView: WKWebView, coordinator: ()) {
        webView.stopLoading()
        webView.loadHTMLString("", baseURL: nil)
    }
}
