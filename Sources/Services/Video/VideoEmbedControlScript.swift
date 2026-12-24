import Foundation
import WebKit

/// Script cho app điều khiển video của trang nhúng, cài **sau** `VideoEmbedMediaScript` (dùng `window.__fbEmbed` của nó)
/// ở mọi frame. Feed video ngắn không cài script này.
///
/// - **Báo trạng thái**: frame có video chính đã chạy thật gửi `VideoEmbedMediaState` về native mỗi 0,5 giây và ngay khi
///   video đổi trạng thái. Video ngắn hơn 60 giây coi là quảng cáo ⇒ báo `available = false`, trang giữ nút của nó.
/// - **Ẩn giao diện trang** (`setAppControls`): mọi thứ trong frame thành `visibility: hidden`, chỉ video phủ kín frame.
///   Frame cha không truy cập được khung con khác host ⇒ con báo lên bằng `postMessage`, cha tự phóng iframe đó ra.
/// - YouTube giữ nút của nó: host YouTube không báo gì.
enum VideoEmbedControlScript {
    static func install(into controller: WKUserContentController) {
        controller.addUserScript(WKUserScript(source: "(\(body))();", injectionTime: .atDocumentStart, forMainFrameOnly: false))
    }

    static let playCall = call("play()")
    static let pauseCall = call("pause()")

    static func seekCall(_ seconds: Double) -> String { call("seek(\(seconds))") }

    static func rateCall(_ rate: Float) -> String { call("setRate(\(rate))") }

    /// `hidesCaptions`: app đang hiện phụ đề của tiện ích ⇒ ẩn luôn lớp phụ đề của trang.
    static func appControlsCall(_ enabled: Bool, hidesCaptions: Bool) -> String {
        call("setAppControls(\(enabled), \(hidesCaptions))")
    }

    private static func call(_ function: String) -> String {
        "window.__fbEmbedControl && window.__fbEmbedControl.\(function);"
    }

    private static let body = #"""
    function () {
        var media = window.__fbEmbed;
        if (window.__fbEmbedControl || !media) { return; }
        if (/(^|\.)(youtube\.com|youtube-nocookie\.com|youtu\.be)$/i.test(location.hostname)) { return; }

        var id = Math.random().toString(36).slice(2);
        var MIN_FILM_SECONDS = 60;
        var started = new WeakSet();
        var lastTimes = new WeakMap();
        var current = null;
        var wasAvailable = false;
        var pausedByApp = false;
        var appControls = false;
        var hidesCaptions = false;
        var filled = null;
        var hadControls = false;
        var childFrame = null;

        var css = `
        html[data-fb-app] { background: #000 !important; }
        html[data-fb-app][data-fb-app] body { background: #000 !important; overflow: hidden !important; }
        html[data-fb-app][data-fb-app] body, html[data-fb-app][data-fb-app] body * { visibility: hidden !important; }
        [data-fb-up][data-fb-up][data-fb-up] {
            transform: none !important; filter: none !important; backdrop-filter: none !important;
            -webkit-backdrop-filter: none !important; perspective: none !important; contain: none !important;
            clip-path: none !important; mask: none !important; -webkit-mask: none !important; will-change: auto !important;
            opacity: 1 !important; animation: none !important; transition: none !important; container-type: normal !important;
        }
        [data-fb-main][data-fb-main][data-fb-main][data-fb-main] {
            visibility: visible !important; display: block !important; position: fixed !important;
            top: 0 !important; left: 0 !important; right: auto !important; bottom: auto !important;
            width: 100% !important; height: 100% !important; min-width: 0 !important; min-height: 0 !important;
            max-width: none !important; max-height: none !important; margin: 0 !important; padding: 0 !important;
            border: 0 !important; border-radius: 0 !important; transform: none !important; opacity: 1 !important;
            object-fit: contain !important; object-position: center !important; background: #000 !important;
            z-index: 2147483646 !important; pointer-events: none !important;
        }
        html[data-fb-captions][data-fb-captions][data-fb-captions] :is(.jw-captions, .vjs-text-track-display, .shaka-text-container,
            .plyr__captions, .art-subtitle) {
            visibility: visible !important; position: fixed !important; z-index: 2147483647 !important;
            pointer-events: none !important;
        }
        html[data-fb-captions][data-fb-captions][data-fb-captions] :is(.jw-captions, .vjs-text-track-display, .shaka-text-container,
            .plyr__captions, .art-subtitle) * { visibility: visible !important; }
        html[data-fb-captions] :is(.jw-captions, .vjs-text-track-display, .shaka-text-container) {
            inset: 0 !important; width: 100% !important; height: 100% !important;
        }
        html[data-fb-captions] :is(.plyr__captions, .art-subtitle) {
            left: 0 !important; right: 0 !important; top: auto !important; bottom: 5% !important; width: 100% !important;
        }`;

        function finite(value) { return typeof value === "number" && isFinite(value) ? value : 0; }

        // Trình phát trong shadow DOM: style của trang không tới được ⇒ gắn thêm vào từng shadow root.
        function addStyle(root) {
            var parent = root === document ? (document.head || document.documentElement) : root;
            if (!parent || parent.querySelector("style[data-fb-style]")) { return; }
            var style = document.createElement("style");
            style.setAttribute("data-fb-style", "");
            style.textContent = css;
            parent.appendChild(style);
        }

        function unfill() {
            if (!filled) { return; }
            filled.removeAttribute("data-fb-main");
            if (hadControls) { filled.setAttribute("controls", ""); }
            filled.__fbUp.forEach(function (node) { node.removeAttribute("data-fb-up"); });
            filled = null;
            document.documentElement.removeAttribute("data-fb-app");
            document.documentElement.removeAttribute("data-fb-captions");
        }

        function fill(node) {
            var root = document.documentElement;
            if (filled !== node) {
                unfill();
                filled = node;
                hadControls = node.tagName === "VIDEO" && node.hasAttribute("controls");
            }
            if (node.tagName === "VIDEO" && node.hasAttribute("controls")) { node.removeAttribute("controls"); }
            addStyle(document);
            // Tính lại mỗi lượt: trang có thể dời video sang chỗ khác.
            var up = [];
            var parent = node.parentNode;
            while (parent) {
                if (parent instanceof ShadowRoot) { addStyle(parent); parent = parent.host; continue; }
                if (!(parent instanceof Element)) { break; }
                up.push(parent);
                parent = parent.parentNode;
            }
            (node.__fbUp || []).forEach(function (old) { if (up.indexOf(old) < 0) { old.removeAttribute("data-fb-up"); } });
            up.forEach(function (item) { if (!item.hasAttribute("data-fb-up")) { item.setAttribute("data-fb-up", ""); } });
            node.__fbUp = up;
            if (!node.hasAttribute("data-fb-main")) { node.setAttribute("data-fb-main", ""); }
            if (!root.hasAttribute("data-fb-app")) { root.setAttribute("data-fb-app", ""); }
            root.toggleAttribute("data-fb-captions", !hidesCaptions);
        }

        function tellParent(on) {
            if (window.parent !== window) { window.parent.postMessage({ __fbEmbedFill: on }, "*"); }
        }

        function layout() {
            if (appControls && current) {
                fill(current);
                tellParent(true);
            } else if (childFrame && childFrame.isConnected) {
                fill(childFrame);
                tellParent(true);
            } else if (filled) {
                unfill();
                tellParent(false);
            }
        }

        window.addEventListener("message", function (event) {
            var data = event.data;
            if (!data || typeof data !== "object" || typeof data.__fbEmbedFill !== "boolean") { return; }
            event.stopImmediatePropagation();
            var frame = Array.from(document.querySelectorAll("iframe, frame")).find(function (item) {
                return item.contentWindow === event.source;
            });
            if (data.__fbEmbedFill) {
                if (!frame || childFrame === frame && filled === frame) { return; }
                childFrame = frame;
            } else if (childFrame === frame || !childFrame || !childFrame.isConnected) {
                childFrame = null;
            } else {
                return;
            }
            layout();
        }, true);

        // Đã phát thật, đủ dài để là phim, và không có quảng cáo ở thẻ video khác đang chạy đè.
        function isAvailable(video) {
            if (!video || !started.has(video)) { return false; }
            if (isFinite(video.duration) && video.duration < MIN_FILM_SECONDS) { return false; }
            if (!video.paused || pausedByApp) { return true; }
            return !media.videos().some(function (other) {
                return other !== video && !other.paused && !other.loop && other.readyState > 2;
            });
        }

        function report() {
            var video = media.mainVideo();
            if (!video && filled && filled.isConnected && filled === current) { video = current; }
            if (video !== current) { current = video; }
            if (video && !video.paused && video.readyState > 2) {
                var before = lastTimes.get(video);
                if (before !== undefined && video.currentTime > before) { started.add(video); }
                lastTimes.set(video, video.currentTime);
            }
            var available = isAvailable(video);
            if (!available && !wasAvailable) { layout(); return; }
            wasAvailable = available;
            // Phim đã chạy ⇒ không còn gì để tự phát; để vòng thử chạy tiếp thì nó bấm phát lại ngay sau khi app dừng phim.
            if (available) { media.stopAutoplay(); }
            layout();
            var buffered = 0;
            for (var i = 0; available && i < video.buffered.length; i += 1) {
                if (video.currentTime >= video.buffered.start(i) - 1 && video.currentTime <= video.buffered.end(i) + 1) {
                    buffered = video.buffered.end(i);
                }
            }
            post({
                id: id, available: available, ended: available && video.ended,
                seconds: available ? finite(video.currentTime) : 0,
                duration: available ? finite(video.duration) : 0,
                buffered: buffered,
                playing: available && !video.paused && !video.ended,
                waiting: available && !video.paused && (video.seeking || video.readyState < 3),
                width: available ? video.videoWidth : 0, height: available ? video.videoHeight : 0
            });
        }

        function post(state) {
            try { window.webkit.messageHandlers.fbEmbedMedia.postMessage(state); } catch (e) {}
        }

        ["play", "playing", "pause", "seeking", "seeked", "waiting", "ended", "durationchange"].forEach(function (type) {
            document.addEventListener(type, function (event) {
                if (type === "play" && event.target === current) { pausedByApp = false; }
                if (event.target === current) { report(); }
            }, true);
        });
        window.addEventListener("pagehide", function () {
            if (wasAvailable) { post({ id: id, available: false }); }
            if (filled) { tellParent(false); }
        });
        setInterval(report, 500);

        Object.defineProperty(window, "__fbEmbedControl", {
            enumerable: false,
            value: {
                play: function () {
                    pausedByApp = false;
                    if (current) { Promise.resolve(current.play()).catch(report); }
                },
                pause: function () {
                    pausedByApp = true;
                    media.stopAutoplay();
                    if (current) { current.pause(); }
                },
                seek: function (seconds) {
                    if (current) { current.currentTime = seconds; report(); }
                },
                setRate: function (rate) {
                    if (current) { current.playbackRate = rate; }
                },
                setAppControls: function (enabled, captionsHidden) {
                    appControls = enabled;
                    hidesCaptions = captionsHidden;
                    layout();
                }
            }
        });
    }
    """#
}
