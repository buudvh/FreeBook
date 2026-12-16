import Foundation

/// Polyfill JS cho `Engine` (trình duyệt ẩn/hiện) — vẫn được nạp **cuối cùng**. Nội dung chuyển nguyên văn từ `JSExecutor.swift` (1.3.481).
enum JSEngineBootstrapScript {
    /// Chuỗi JS, `evaluateScript` ngay sau khi khai báo trong `JSExecutor`.
    static let source = """
    var Engine = {
        newBrowser: function() {
            var browserId = "browser_" + Math.random().toString(36).substr(2, 9);
            _nativeBrowserNew(browserId);
            return {
                _id: browserId,
                launch: function(url, timeout) {
                    console.log("🤖 [Engine.Browser] launch(" + url + ")");
                    // Hợp đồng: không ghi timeout ⇒ chờ tối đa 30 s; trang xong sớm (`didFinish`) vẫn trả ngay.
                    var html = _nativeBrowserLaunch(this._id, url == null ? "" : String(url), timeout || 30000);
                    return Html.parseWithBase(html, url);
                },
                launchAsync: function(url) {
                    console.log("🤖 [Engine.Browser] launchAsync(" + url + ")");
                    _nativeBrowserLaunchAsync(this._id, url);
                },
                loadHtml: function(a, b, timeout) {
                    // Hợp đồng: loadHtml(url, html). Có tiện ích gọi ngược (html, url) ⇒ tham số nào là URL http(s) thì là URL gốc.
                    var looksUrl = function(s) {
                        if (typeof s !== "string") { return false; }
                        var t = s.trim().toLowerCase();
                        return t.indexOf("http://") === 0 || t.indexOf("https://") === 0;
                    };
                    var url = a, html = b;
                    if (!looksUrl(a) && looksUrl(b)) { url = b; html = a; }
                    url = url == null ? "" : String(url);
                    console.log("🤖 [Engine.Browser] loadHtml(" + url + ")");
                    var result = _nativeBrowserLoadHtml(this._id, html == null ? "" : String(html), url, timeout || 15000);
                    return url ? Html.parseWithBase(result, url) : Html.parse(result || "");
                },
                html: function(timeout) {
                    if (timeout && timeout > 0) {
                        sleep(timeout);
                    }
                    var html = _nativeBrowserGetHtml(this._id);
                    return Html.parse(html || "");
                },
                close: function() {
                    console.log("🤖 [Engine.Browser] close()");
                    _nativeBrowserClose(this._id);
                },
                setUserAgent: function(ua) {
                    console.log("🤖 [Engine.Browser] setUserAgent(" + ua + ")");
                    // Giữ cho mọi lần launch / loadHtml sau; chuỗi rỗng ⇒ về UA mặc định của tiện ích.
                    _nativeBrowserSetUserAgent(this._id, ua == null ? "" : String(ua));
                },
                callJs: function(script, waitTime) {
                    console.log("🤖 [Engine.Browser] callJs()");
                    // Trả chuỗi nguyên thuỷ; `.text()` / `.select()` trên kết quả chạy qua String.prototype ở cuối file
                    // (chỉ với chuỗi vừa ghi ở đây).
                    var result = _nativeBrowserCallJs(this._id, script, waitTime || 0);
                    if (typeof __fbCallJsResults !== "undefined") { __fbCallJsResults.remember(result); }
                    return result;
                },
                waitUrl: function(urls, timeout) {
                    console.log("🤖 [Engine.Browser] waitUrl()");
                    return _nativeBrowserWaitUrl(this._id, urls, timeout || 15000);
                },
                block: function(patterns) {
                    console.log("🤖 [Engine.Browser] block()");
                    var arr = Array.isArray(patterns) ? patterns : [patterns];
                    _nativeBrowserBlock(this._id, arr);
                },
                urls: function() {
                    return _nativeBrowserGetUrls(this._id);
                },
                getVariable: function(varName) {
                    // Hợp đồng: đọc kho do trang ghi bằng `_callNativeFunction(JSON.stringify(['putVariable', tên, giá trị]))`
                    // (code chạy qua callJs), không đọc biến toàn cục của trang. Kho xoá mỗi lần launch / launchAsync / loadHtml.
                    var raw = _nativeBrowserGetVariable(this._id, varName == null ? "" : String(varName));
                    if (typeof raw !== "string" || raw === "") { return undefined; }
                    try { return JSON.parse(raw); } catch (e) { return undefined; }
                },
                waitForReady: function(probeScript, timeout, interval, stablePasses) {
                    console.log("🤖 [Engine.Browser] waitForReady()");
                    var jsonStr = _nativeBrowserWaitForReady(
                        this._id,
                        probeScript || "",
                        timeout || 30000,
                        interval || 250,
                        stablePasses || 2
                    );
                    try {
                        return JSON.parse(jsonStr);
                    } catch(e) {
                        return { ready: false, failed: true, reason: "Failed to parse result JSON: " + e.message, timedOut: false, cancelled: false };
                    }
                }
            };
        },
        newVisibleBrowser: function(title) {
            var browserId = "visible_browser_" + Math.random().toString(36).substr(2, 9);
            _nativeBrowserNewVisible(browserId, title || "");
            return {
                _id: browserId,
                launch: function(url, timeout) {
                    console.log("👁️ [Engine.VisibleBrowser] launch(" + url + ")");
                    var html = _nativeBrowserLaunchVisible(this._id, url, timeout || 15000);
                    return Html.parseWithBase(html, url);
                },
                launchAsync: function(url) {
                    console.log("👁️ [Engine.VisibleBrowser] launchAsync(" + url + ")");
                    _nativeBrowserLaunchAsyncVisible(this._id, url);
                },
                html: function(timeout) {
                    if (timeout && timeout > 0) {
                        sleep(timeout);
                    }
                    var html = _nativeBrowserGetHtmlVisible(this._id);
                    return Html.parse(html || "");
                },
                close: function() {
                    console.log("👁️ [Engine.VisibleBrowser] close()");
                    _nativeBrowserCloseVisible(this._id);
                },
                setUserAgent: function(ua) {
                    console.log("👁️ [Engine.VisibleBrowser] setUserAgent(" + ua + ")");
                },
                callJs: function(script, waitTime) {
                    console.log("👁️ [Engine.VisibleBrowser] callJs()");
                    var result = _nativeBrowserCallJsVisible(this._id, script, waitTime || 0);
                    return result;
                },
                waitUrl: function(urls, timeout) {
                    console.log("👁️ [Engine.VisibleBrowser] waitUrl()");
                    return _nativeBrowserWaitUrlVisible(this._id, urls, timeout || 15000);
                },
                block: function(patterns) {
                    console.log("👁️ [Engine.VisibleBrowser] block()");
                    var arr = Array.isArray(patterns) ? patterns : [patterns];
                    _nativeBrowserBlockVisible(this._id, arr);
                },
                urls: function() {
                    return _nativeBrowserGetUrlsVisible(this._id);
                },
                getVariable: function(varName) {
                    return this.callJs(varName, 0);
                },
                waitForReady: function(probeScript, timeout, interval, stablePasses) {
                    console.log("👁️ [Engine.VisibleBrowser] waitForReady()");
                    var jsonStr = _nativeBrowserWaitForReadyVisible(
                        this._id,
                        probeScript || "",
                        timeout || 30000,
                        interval || 250,
                        stablePasses || 2
                    );
                    try {
                        return JSON.parse(jsonStr);
                    } catch(e) {
                        return { ready: false, failed: true, reason: "Failed to parse result JSON: " + e.message, timedOut: false, cancelled: false };
                    }
                }
            };
        }
    };

    // Hợp đồng: kết quả `browser.callJs` (một chuỗi) "được parse thành HtmlElement", vd `browser.callJs("document.title", 5000).text()`.
    // Nhưng tiện ích cũ dùng kết quả như chuỗi nguyên thuỷ (`JSON.parse(browser.callJs(…) || "{}")`, `String(value)` rồi cắt
    // `<body>`) ⇒ callJs vẫn trả chuỗi, còn `text` / `html` / `select` / `selectFirst` được gắn vào String.prototype dưới
    // dạng **getter**: chỉ chuỗi trùng một trong 32 kết quả callJs (khác rỗng) gần nhất mới thấy hàm (parse bằng
    // `Html.parse` rồi gọi hàm cùng tên của tài liệu); mọi chuỗi khác vẫn thấy `undefined` như trước — code kiểu
    // `x.text ? x.text() : x` hay `cleanText(o.bottom && o.bottom.text)` với `x` / `o.bottom` là chuỗi không đổi hành vi.
    // Không enumerable, không đè hàm đã có, chỉ gắn hàm mà tài liệu của `Html.parse` thật sự có (`selectFirst` thiếu thì
    // dùng `select(q).first()`). Tiện ích tự gán `String.prototype.text = …` thì bản của tiện ích thắng.
    (function (global) {
        var recent = [];
        var remember = function (value) {
            if (typeof value !== "string" || value === "") { return; }
            var at = recent.indexOf(value);
            if (at !== -1) { recent.splice(at, 1); }
            recent.push(value);
            if (recent.length > 32) { recent.shift(); }
        };
        try {
            Object.defineProperty(global, "__fbCallJsResults", { value: { remember: remember }, enumerable: false });
        } catch (e) {}
        var probe;
        try { probe = Html.parse(""); } catch (e) { return; }
        var define = function (name, call) {
            if (name in String.prototype) { return; }
            Object.defineProperty(String.prototype, name, {
                enumerable: false,
                configurable: true,
                get: function () {
                    var text = String(this);
                    if (recent.indexOf(text) === -1) { return undefined; }
                    return function () { return call(Html.parse(text), arguments); };
                },
                set: function (value) {
                    if (this !== String.prototype) { return; }
                    Object.defineProperty(String.prototype, name, { value: value, writable: true, configurable: true, enumerable: false });
                }
            });
        };
        ["text", "html", "select", "attr"].forEach(function (name) {
            if (typeof probe[name] !== "function") { return; }
            define(name, function (doc, args) { return doc[name].apply(doc, args); });
        });
        if (typeof probe.select === "function") {
            define("selectFirst", function (doc, args) {
                if (typeof doc.selectFirst === "function") { return doc.selectFirst.apply(doc, args); }
                return doc.select(args[0]).first();
            });
        }
    })(this);
    """
}
