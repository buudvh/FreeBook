import Foundation

/// Polyfill JS cho `fetch` — gọi xuống block `_nativeSyncFetch`. Nội dung chuyển nguyên văn từ `JSExecutor.swift` (1.3.481).
enum JSFetchBootstrapScript {
    /// Chuỗi JS, `evaluateScript` ngay sau khi khai báo trong `JSExecutor`.
    static let source = """
    var fetch = function(url, options) {
        var originalUrl = url;
        var originalHeaders = (options && options.headers) ? options.headers : {};

        if (options && options.queries && typeof options.queries === 'object') {
            var qParams = [];
            for (var qKey in options.queries) {
                if (options.queries.hasOwnProperty(qKey)) {
                    var qVal = options.queries[qKey];
                    qParams.push(encodeURIComponent(qKey) + "=" + encodeURIComponent(qVal !== null && qVal !== undefined ? qVal : ""));
                }
            }
            if (qParams.length > 0) {
                var queryString = qParams.join("&");
                if (url.indexOf("?") === -1) {
                    url = url + "?" + queryString;
                } else {
                    if (url.endsWith("?") || url.endsWith("&")) {
                        url = url + queryString;
                    } else {
                        url = url + "&" + queryString;
                    }
                }
            }
        }

        if (options && options.body && typeof options.body === 'object') {
            var params = [];
            for (var key in options.body) {
                if (options.body.hasOwnProperty(key)) {
                    var val = options.body[key];
                    params.push(encodeURIComponent(key) + "=" + encodeURIComponent(val !== null && val !== undefined ? val : ""));
                }
            }
            options.body = params.join("&");
            if (!options.headers) {
                options.headers = {};
            }
            var hasContentType = false;
            for (var h in options.headers) {
                if (h.toLowerCase() === 'content-type') {
                    hasContentType = true;
                    break;
                }
            }
            if (!hasContentType) {
                options.headers["Content-Type"] = "application/x-www-form-urlencoded";
            }
        }

        var res = _nativeSyncFetch(url, options || null);
        var hasOwn = Object.prototype.hasOwnProperty;
        // res.headers (hợp đồng): khoá viết thường, giá trị đầu tiên. Khoá viết như máy chủ gửi (`Content-Type`) giữ làm
        // alias không liệt kê ⇒ code cũ đọc `headers["Content-Type"]` vẫn chạy, còn `for…in` / `Object.keys` /
        // `JSON.stringify` chỉ thấy khoá viết thường.
        var rawHeaders = res.headers || {};
        var headersMap = {};
        for (var hk in rawHeaders) {
            if (!hasOwn.call(rawHeaders, hk)) continue;
            var lowerKey = hk.toLowerCase();
            if (!hasOwn.call(headersMap, lowerKey)) headersMap[lowerKey] = rawHeaders[hk];
            if (hk !== lowerKey && !hasOwn.call(headersMap, hk)) {
                Object.defineProperty(headersMap, hk, { value: headersMap[lowerKey], enumerable: false, writable: true, configurable: true });
            }
        }
        // response.header(name): không phân biệt hoa thường, thiếu thì "" (hợp đồng; trước đây null). Chỉ trả chuỗi ⇒
        // `header("get")` không trả chính hàm `get` gắn trên map.
        var headerValue = function(name) {
            if (name === undefined || name === null) return "";
            var lower = String(name).toLowerCase();
            var value = hasOwn.call(headersMap, lower) ? headersMap[lower] : undefined;
            return typeof value === "string" ? value : "";
        };
        // request.headers: header script truyền (giữ nguyên chữ hoa/thường) + khoá chữ thường cho mỗi header thật sự gửi
        // đi (kể cả Cookie của kho), để `res.request.headers.cookie` đọc được.
        var requestHeaders = {};
        for (var rk in originalHeaders) {
            if (hasOwn.call(originalHeaders, rk)) requestHeaders[rk] = originalHeaders[rk];
        }
        var sentHeaders = res.requestHeaders || {};
        for (var sk in sentHeaders) {
            if (hasOwn.call(sentHeaders, sk)) requestHeaders[sk.toLowerCase()] = sentHeaders[sk];
        }
        var responseObj = {
            ok: res.status >= 200 && res.status < 300,
            status: res.status,
            statusText: res.statusText || (res.status === 200 ? "OK" : "Status " + res.status),
            // Không tới được máy chủ ⇒ native trả `url: ""` (hợp đồng) — giữ rỗng; nhánh không trả `url` ⇒ URL gốc.
            url: (typeof res.url === "string") ? res.url : originalUrl,
            headers: headersMap,
            header: headerValue,
            html: function(encoding) {
                var htmlText = "";
                if (encoding && res.raw) {
                    htmlText = _nativeDecodeBase64(res.raw, encoding);
                } else {
                    htmlText = res.html || "";
                }
                return Html.parseWithBase(htmlText, res.url || originalUrl);
            },
            text: function(encoding) {
                if (encoding && res.raw) {
                    return _nativeDecodeBase64(res.raw, encoding);
                }
                return res.html || "";
            },
            json: function() {
                // Hợp đồng: thân rỗng (lỗi mạng, 204…) hoặc không phải JSON ⇒ ném lỗi; trước đây thân rỗng ra `{}`.
                var body = res.html || "";
                if (!body) throw new Error("json(): phản hồi rỗng (HTTP " + res.status + ")");
                return JSON.parse(body);
            },
            base64: function() {
                return res.raw || "";
            },
            blob: function() {
                var contentType = headerValue("content-type") || "application/octet-stream";
                var rawBase64 = res.raw || "";
                return {
                    size: Math.round(rawBase64.length * 3 / 4),
                    type: contentType,
                    base64: function() { return rawBase64; }
                };
            },
            request: {
                url: originalUrl,
                headers: requestHeaders
            }
        };

        // `headers.get(name)` = `header(name)`; không liệt kê để `for…in` / `JSON.stringify` của headers chỉ có header.
        Object.defineProperty(headersMap, "get", { value: headerValue, enumerable: false, writable: true, configurable: true });

        return responseObj;
    };
    """
}
