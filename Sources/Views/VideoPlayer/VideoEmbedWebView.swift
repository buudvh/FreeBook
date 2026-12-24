import SwiftUI
import WebKit

/// WebView **hiển thị** cho kế hoạch `.embed` (track `webview` không bắt được link media):
/// nhúng nguyên trang xem. Không có timeSkip, phụ đề hay lưu giây.
///
/// `updateUIView` chạy theo mỗi lần màn cha vẽ lại ⇒ so với nội dung đã nạp trong Coordinator,
/// chỉ nạp lại khi thật sự đổi trang. Trang chỉ nhận `User-Agent` và `Referer` (hợp đồng extension), lấy từ `EmbedContent`.
///
/// Chặn QC / chế độ máy tính theo tiện ích (`extensionPackageId`, tính lại mỗi lần nạp trang mới); UA tiện ích tự khai
/// thắng chế độ máy tính, không khai thì UA theo chế độ (iPhone/macOS).
///
/// `pauseRequest` (`VideoPlaybackSession.embedPauseRequest`) đổi ⇒ dừng mọi media của trang (TTS bắt đầu đọc); giá
/// trị lúc tạo WebView chỉ làm mốc, không dừng.
///
/// Tự phát (`autoplays`, chỉ xét lúc nạp trang) và tắt tiếng (`isMuted`, đổi lúc nào cũng được) chạy qua
/// `VideoEmbedMediaScript`; người dùng bật / tắt tiếng bằng nút của trang ⇒ `onMutedByPage`.
struct VideoEmbedWebView: UIViewRepresentable {
    let content: VideoPlaybackSession.EmbedContent
    let pauseRequest: Int
    /// Tiện ích của phim (`VideoPlaybackSession.launch?.extensionPackageId`); `nil` ⇒ chặn QC theo cài đặt chung.
    let extensionPackageId: String?
    let isMuted: Bool
    let autoplays: Bool
    let onMutedByPage: @MainActor (Bool) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        // Bỏ Hình trong hình của hệ thống khỏi app (1.3.751) — kể cả nút PiP của trình phát trong trang.
        configuration.allowsPictureInPictureMediaPlayback = false

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.navigationDelegate = context.coordinator
        configuration.userContentController.add(context.coordinator, name: VideoEmbedMediaScript.handlerName)
        context.coordinator.appliedPauseRequest = pauseRequest
        context.coordinator.extensionPackageId = extensionPackageId
        context.coordinator.isMuted = isMuted
        context.coordinator.autoplays = autoplays
        context.coordinator.onMutedByPage = onMutedByPage
        context.coordinator.load(content, into: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.extensionPackageId = extensionPackageId
        context.coordinator.autoplays = autoplays
        context.coordinator.onMutedByPage = onMutedByPage
        context.coordinator.applyMuted(isMuted, to: webView)
        context.coordinator.load(content, into: webView)
        if context.coordinator.appliedPauseRequest != pauseRequest {
            context.coordinator.appliedPauseRequest = pauseRequest
            context.coordinator.stopAutoplay(in: webView)
            webView.pauseAllMediaPlayback(completionHandler: {})
        }
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        // Gỡ delegate trước: trang trống dưới đây không được bị luật chặn điều hướng huỷ. Dừng hẳn media của trang;
        // nếu không, tiếng phim còn chạy sau khi rời màn.
        webView.navigationDelegate = nil
        webView.configuration.userContentController.removeScriptMessageHandler(forName: VideoEmbedMediaScript.handlerName)
        webView.configuration.userContentController.removeAllUserScripts()
        webView.stopLoading()
        webView.loadHTMLString("", baseURL: nil)
        coordinator.reset()
    }

    /// Chặn quảng cáo chuyển hướng: domain trong danh sách chặn chung (`isEngineDomainBlocked`) bị huỷ ở mọi frame
    /// khi tiện ích bật chặn QC; sau khi trang đầu nạp xong, khung chính (main frame) không được rời host của trang đó —
    /// iframe vẫn tự do.
    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        /// Lượt yêu cầu dừng media đã áp dụng (`VideoEmbedWebView.pauseRequest`).
        var appliedPauseRequest = 0
        var extensionPackageId: String?
        var isMuted = false
        var autoplays = true
        var onMutedByPage: (@MainActor (Bool) -> Void)?
        /// Đã bị yêu cầu dừng ⇒ frame còn đang nạp cũng không được tự phát nữa.
        private var isAutoplayStopped = false
        /// Mọi frame của trang đang hiện đã chạy `VideoEmbedMediaScript` (`evaluateJavaScript` phải gọi từng frame).
        private var frames: [WKFrameInfo] = []
        /// Decision đã áp cho trang đang nạp — mọi frame dùng chung (không tính theo host iframe).
        private var decision = WebContentPolicy.decision(for: .excluded)
        private var loadedContent: VideoPlaybackSession.EmbedContent?
        /// Host khung chính sau lần nạp đầu (cập nhật tới `didFinish` để chuyển hướng lúc nạp vẫn đi qua).
        private var pinnedHost: String?
        private var isInitialLoadFinished = false

        func load(_ content: VideoPlaybackSession.EmbedContent, into webView: WKWebView) {
            guard loadedContent != content else { return }
            loadedContent = content
            pinnedHost = nil
            isInitialLoadFinished = false
            frames = []
            isAutoplayStopped = false
            installMediaScript(into: webView)
            decision = WebContentPolicy.decision(for: .extensionContent(packageId: extensionPackageId))
            switch content {
            case .page(let url, let referer, let userAgent):
                WebContentConfigurator.apply(decision, to: webView, explicitUserAgent: userAgent)
                var request = URLRequest(url: url)
                if let referer, !referer.isEmpty {
                    request.setValue(referer, forHTTPHeaderField: "Referer")
                }
                webView.load(request)
            case .html(let html, let baseURL, let userAgent):
                WebContentConfigurator.apply(decision, to: webView, explicitUserAgent: userAgent)
                webView.loadHTMLString(html, baseURL: baseURL)
            }
        }

        private func installMediaScript(into webView: WKWebView) {
            VideoEmbedMediaScript.install(
                into: webView.configuration.userContentController,
                muted: isMuted,
                autoplay: autoplays && !isAutoplayStopped
            )
        }

        func applyMuted(_ muted: Bool, to webView: WKWebView) {
            guard isMuted != muted else { return }
            isMuted = muted
            // Frame nạp sau (đổi server trong trang, iframe chậm) cũng phải theo trạng thái mới.
            installMediaScript(into: webView)
            callFrames(VideoEmbedMediaScript.setMutedCall(muted), in: webView)
        }

        func stopAutoplay(in webView: WKWebView) {
            isAutoplayStopped = true
            installMediaScript(into: webView)
            callFrames(VideoEmbedMediaScript.stopAutoplayCall, in: webView)
        }

        /// Frame đã rời trang thì WebKit trả lỗi, bỏ qua.
        func callFrames(_ script: String, in webView: WKWebView) {
            for frame in frames {
                webView.evaluateJavaScript(script, in: frame, in: .page, completionHandler: nil)
            }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let event = message.body as? String else { return }
            switch event {
            case "ready":
                if message.frameInfo.isMainFrame { frames = [] }
                frames.append(message.frameInfo)
                // Frame có thể mang script cũ hơn trạng thái hiện tại.
                let sync = VideoEmbedMediaScript.setMutedCall(isMuted) + (isAutoplayStopped ? VideoEmbedMediaScript.stopAutoplayCall : "")
                message.webView?.evaluateJavaScript(sync, in: message.frameInfo, in: .page, completionHandler: nil)
            case "muted", "unmuted":
                AppLogger.shared.log("🔈 [VideoEmbed] Người dùng \(event == "muted" ? "tắt" : "bật") tiếng trong trang nhúng")
                onMutedByPage?(event == "muted")
            default:
                break
            }
        }

        func reset() {
            frames = []
            onMutedByPage = nil
            loadedContent = nil
            pinnedHost = nil
            isInitialLoadFinished = false
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            preferences: WKWebpagePreferences,
            decisionHandler: @escaping (WKNavigationActionPolicy, WKWebpagePreferences) -> Void
        ) {
            if navigationAction.targetFrame?.isMainFrame == true {
                preferences.preferredContentMode = WebContentConfigurator.contentMode(for: decision)
            }
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow, preferences)
                return
            }
            if decision.adBlock, isEngineDomainBlocked(url.absoluteString) {
                decisionHandler(.cancel, preferences)
                return
            }
            // `targetFrame == nil` = mở cửa sổ mới (popup quảng cáo) ⇒ xét như khung chính.
            let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
            if isMainFrame, isInitialLoadFinished, Self.isWebURL(url), !Self.host(url.host, isWithin: pinnedHost) {
                AppLogger.shared.log("🚫 [VideoEmbed] Chặn khung chính rời host trang nhúng: \(url.host ?? "?")")
                decisionHandler(.cancel, preferences)
                return
            }
            decisionHandler(.allow, preferences)
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            guard !isInitialLoadFinished else { return }
            pinnedHost = webView.url?.host?.lowercased()
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard !isInitialLoadFinished else { return }
            pinnedHost = webView.url?.host?.lowercased()
            isInitialLoadFinished = true
        }

        private static func isWebURL(_ url: URL) -> Bool {
            let scheme = url.scheme?.lowercased()
            return scheme == "http" || scheme == "https"
        }

        /// Cùng host, hoặc host con/cha của nhau (`www.a.com` ↔ `a.com`, `player.a.com` ↔ `a.com`).
        /// Không có host ghim (HTML nạp không `baseURL`) ⇒ mọi điều hướng http(s) của khung chính đều bị chặn.
        private static func host(_ candidate: String?, isWithin pinned: String?) -> Bool {
            guard let candidate = candidate?.lowercased(), let pinned, !pinned.isEmpty else { return false }
            return candidate == pinned || candidate.hasSuffix("." + pinned) || pinned.hasSuffix("." + candidate)
        }
    }
}
