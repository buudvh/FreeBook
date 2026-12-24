import Foundation
import WebKit

/// Script điều khiển media của trang nhúng (`VideoEmbedWebView`): tự phát và tắt tiếng theo app.
///
/// Chạy `atDocumentStart` ở **mọi** frame (trình phát thường nằm trong iframe khác host). Mỗi frame gửi `ready` về
/// native; native gọi lại `window.__fbEmbed` theo từng `WKFrameInfo` (`evaluateJavaScript` thường chỉ tới khung chính).
///
/// - **Tắt tiếng**: chặn ở `play()`, `loadstart`, `play`, `volumechange` nên trang tự bật tiếng cũng bị tắt lại. Chỉ khi
///   video app đã thấy đổi sang có tiếng ngay sau một cú chạm thật (`isTrusted`) thì mới coi là người dùng bật: thôi giữ
///   tắt tiếng và báo `unmuted` về native.
/// - **Tự phát**: thử lại tới khi có video lớn chạy thật, người dùng chạm vào trang, hoặc hết 60 giây. Chỉ gọi API phát của
///   JW Player / YouTube hoặc `video.play()`, **không** giả lập cú bấm (dễ trúng quảng cáo mở tab).
/// - Gắn `playsinline` trước khi phát, không thì iPhone tự bung video ra toàn màn hình.
enum VideoEmbedMediaScript {
    static let handlerName = "fbEmbedMedia"

    /// Thay script đã cài bằng bản mang trạng thái mới; có hiệu lực với các frame nạp sau đó.
    static func install(into controller: WKUserContentController, muted: Bool, autoplay: Bool) {
        controller.removeAllUserScripts()
        controller.addUserScript(WKUserScript(
            source: source(muted: muted, autoplay: autoplay),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        ))
    }

    static func setMutedCall(_ muted: Bool) -> String {
        "window.__fbEmbed && window.__fbEmbed.setMuted(\(muted));"
    }

    static let stopAutoplayCall = "window.__fbEmbed && window.__fbEmbed.stopAutoplay();"

    static func source(muted: Bool, autoplay: Bool) -> String {
        "(\(body))(\(muted), \(autoplay));"
    }

    private static let body = #"""
    function (wantMuted, wantPlay) {
        if (window.__fbEmbed || !window.HTMLMediaElement) { return; }

        var known = new Set();
        var mutedByApp = new Set();
        var lastGesture = -1e9;
        var timer = null;
        var pending = false;
        var failures = 0;
        var playerCalls = 0;
        var nativePlay = HTMLMediaElement.prototype.play;

        function post(name) {
            try { window.webkit.messageHandlers.fbEmbedMedia.postMessage(name); } catch (e) {}
        }

        function hasRecentGesture() { return performance.now() - lastGesture < 1000; }

        function mute(node) {
            mutedByApp.add(node);
            node.muted = true;
        }

        // Gặp media lần đầu, hoặc trạng thái tiếng của nó vừa có thể đổi.
        function check(node) {
            if (!(node instanceof HTMLMediaElement)) { return; }
            var isNew = !known.has(node);
            if (isNew) {
                known.add(node);
                if (node.tagName === "VIDEO") {
                    node.setAttribute("playsinline", "");
                    node.setAttribute("webkit-playsinline", "");
                }
            }
            if (wantMuted && !node.muted) {
                if (!isNew && hasRecentGesture()) {
                    wantMuted = false;
                    mutedByApp.clear();
                    post("unmuted");
                } else {
                    mute(node);
                }
            } else if (!wantMuted && !isNew && node.muted && hasRecentGesture() && isMainVideo(node)) {
                wantMuted = true;
                post("muted");
            }
        }

        function scan() {
            document.querySelectorAll("video, audio").forEach(check);
        }

        function area(node) {
            var rect = node.getBoundingClientRect();
            return rect.width * rect.height;
        }

        // Video chiếm phần lớn khung, không phải ảnh động quảng cáo hay video xem trước nhỏ.
        function isMainVideo(node) {
            return node.tagName === "VIDEO" && node.isConnected
                && area(node) >= window.innerWidth * window.innerHeight * 0.25 && area(node) > 10000;
        }

        function mainVideo() {
            var best = null;
            known.forEach(function (node) {
                if (isMainVideo(node) && (!best || area(node) > area(best))) { best = node; }
            });
            return best;
        }

        function stopAutoplay() {
            if (timer !== null) { clearInterval(timer); }
            timer = null;
        }

        // JW Player và YouTube chỉ gắn nguồn cho thẻ video khi phát qua API của chúng.
        function playThroughPlayer() {
            try {
                if (typeof window.jwplayer === "function") {
                    var jw = window.jwplayer();
                    var state = jw && typeof jw.getState === "function" ? jw.getState() : null;
                    if (state === "idle" || state === "paused") { jw.play(); return true; }
                    if (state) { return true; }
                }
                var youtube = document.getElementById("movie_player");
                if (youtube && typeof youtube.playVideo === "function") { youtube.playVideo(); return true; }
            } catch (e) {}
            return false;
        }

        function tryPlay() {
            if (pending) { return; }
            scan();
            var video = mainVideo();
            if (video && !video.paused) { return; }
            if (playerCalls < 6 && playThroughPlayer()) { playerCalls += 1; return; }
            var hasSource = video && (video.currentSrc || video.srcObject || video.querySelector("source[src]"));
            if (!hasSource) { return; }
            pending = true;
            Promise.resolve(video.play()).catch(function () {
                failures += 1;
                if (failures >= 12) { stopAutoplay(); }
            }).then(function () { pending = false; });
        }

        HTMLMediaElement.prototype.play = function () {
            check(this);
            return nativePlay.apply(this, arguments);
        };

        ["loadstart", "loadedmetadata", "play", "volumechange"].forEach(function (type) {
            document.addEventListener(type, function (event) { check(event.target); }, true);
        });
        document.addEventListener("playing", function (event) {
            if (event.target instanceof HTMLMediaElement && isMainVideo(event.target)) { stopAutoplay(); }
        }, true);
        ["touchend", "pointerdown", "click", "keydown"].forEach(function (type) {
            window.addEventListener(type, function (event) {
                if (!event.isTrusted) { return; }
                lastGesture = performance.now();
                stopAutoplay();
            }, true);
        });
        document.addEventListener("DOMContentLoaded", scan);

        Object.defineProperty(window, "__fbEmbed", {
            enumerable: false,
            value: {
                setMuted: function (muted) {
                    if (muted === wantMuted) { return; }
                    // Đổi từ app, không phải từ cú chạm trong trang.
                    lastGesture = -1e9;
                    wantMuted = muted;
                    scan();
                    if (muted) { return; }
                    known.forEach(function (node) {
                        if (mutedByApp.has(node) || isMainVideo(node)) { node.muted = false; }
                    });
                    mutedByApp.clear();
                },
                stopAutoplay: stopAutoplay,
                mainVideo: function () { scan(); return mainVideo(); },
                videos: function () {
                    return Array.from(known).filter(function (node) { return node.tagName === "VIDEO" && node.isConnected; });
                }
            }
        });

        if (wantPlay) {
            timer = setInterval(tryPlay, 500);
            setTimeout(stopAutoplay, 60000);
        }
        post("ready");
    }
    """#
}
