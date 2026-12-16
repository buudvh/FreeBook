import Foundation

/// Polyfill JS cho `Script`/`Http` (hợp đồng tiện ích). Nội dung chuyển nguyên văn từ `JSExecutor.swift` (1.3.481).
enum JSScriptHttpBootstrapScript {
    /// Chuỗi JS, `evaluateScript` ngay sau khi khai báo trong `JSExecutor`.
    static let source = """
    var Script = {
        // Hợp đồng: tham số đầu là mã nguồn, chạy trong engine riêng (JSContext khác, không có helper lõi) rồi gọi
        // `functionName` với các tham số sau nó — `_nativeScriptExecute` (`JSExecutor+IsolatedScript`). Nhánh tên file cũ
        // (`x.js` / chuỗi ngắn không dấu cách, `;`, `{`, xuống dòng) vẫn `load` vào context của tiện ích rồi tra hàm ở
        // đó như trước; tham số đầu không phải chuỗi (bản cũ `eval` nó là không làm gì) cũng tra hàm ở đó như trước.
        // Engine riêng thiếu biến / hàm (mã cào từ trang dùng `atob`, `console`, biến của tiện ích…) ⇒ native báo
        // `retryInExtensionContext` ⇒ chạy lại kiểu cũ: `eval` mã nguồn ngay trong hàm này rồi tra hàm như trên.
        execute: function(scriptOrName, functionName) {
            var args = Array.prototype.slice.call(arguments, 2);
            try {
                var inExtensionContext = typeof scriptOrName !== 'string';
                if (!inExtensionContext && typeof load === 'function') {
                    var trimmed = scriptOrName.trim();
                    if (trimmed.endsWith(".js") || (!trimmed.includes(";") && !trimmed.includes("\\n") && !trimmed.includes("{") && !trimmed.includes(" "))) {
                        load(trimmed.endsWith(".js") ? trimmed : (trimmed + ".js"));
                        inExtensionContext = true;
                    }
                }
                if (!inExtensionContext) {
                    var outcome = _nativeScriptExecute(scriptOrName, String(functionName), args);
                    if (!outcome) throw new Error("Script.execute: engine đã giải phóng");
                    if (!outcome.retryInExtensionContext) {
                        if (outcome.error !== undefined) {
                            var isolatedError = new Error(outcome.error);
                            isolatedError.scriptExecuteLogged = outcome.logged === true;
                            throw isolatedError;
                        }
                        return outcome.value;
                    }
                    eval(scriptOrName);
                }
                var fn = eval(functionName);
                if (typeof fn === 'function') {
                    return fn.apply(null, args);
                }
                throw new Error("Function '" + functionName + "' is not defined or not a function.");
            } catch (e) {
                if (!(e && e.scriptExecuteLogged)) console.log("❌ Script.execute error: " + (e && e.message));
                throw e;
            }
        }
    };

    var Http = {
        _request: function(method, url) {
            var req = {
                _url: url,
                _method: method || "GET",
                _headers: {},
                _params: {},
                _queries: {},
                _body: null,
                _timeout: 0,

                header: function(key, value) {
                    this._headers[key] = value;
                    return this;
                },

                // Một hàm cho hai nghĩa (trước có hai khoá `headers`, bản sau đè ⇒ `.headers({...})` gửi request ngay và
                // chuỗi lệnh gãy): có tham số ⇒ gộp header, trả builder; không tham số ⇒ chạy request, trả header phản hồi.
                headers: function(dict) {
                    if (arguments.length === 0) {
                        return this._execute().headers;
                    }
                    if (dict && typeof dict === 'object') {
                        for (var key in dict) {
                            this._headers[key] = dict[key];
                        }
                    }
                    return this;
                },

                // Hợp đồng: `queries` luôn vào URL (cả POST); `params` giữ cách cũ (POST không body ⇒ thành body form).
                queries: function(dict) {
                    if (dict && typeof dict === 'object') {
                        for (var key in dict) {
                            this._queries[key] = dict[key];
                        }
                    }
                    return this;
                },

                timeout: function(ms) {
                    this._timeout = Number(ms) || 0;
                    return this;
                },

                param: function(key, value) {
                    this._params[key] = value;
                    return this;
                },

                params: function(dict) {
                    if (dict) {
                        for (var key in dict) {
                            this._params[key] = dict[key];
                        }
                    }
                    return this;
                },

                body: function(content) {
                    this._body = content;
                    return this;
                },

                contentType: function(type) {
                    this._headers["Content-Type"] = type;
                    return this;
                },

                _execute: function() {
                    var finalUrl = this._url;
                    var paramKeys = Object.keys(this._params);
                    if (paramKeys.length > 0) {
                        var queryString = paramKeys.map(function(key) {
                            var val = req._params[key];
                            return encodeURIComponent(key) + "=" + encodeURIComponent(val !== null && val !== undefined ? val : "");
                        }).join("&");

                        if (this._method.toUpperCase() === "GET") {
                            finalUrl += (finalUrl.indexOf("?") >= 0 ? "&" : "?") + queryString;
                        } else if (!this._body) {
                            this._body = queryString;
                            if (!this._headers["Content-Type"]) {
                                this._headers["Content-Type"] = "application/x-www-form-urlencoded";
                            }
                        }
                    }

                    var options = {
                        method: this._method,
                        headers: this._headers,
                        body: this._body,
                        queries: this._queries
                    };
                    if (this._timeout > 0) {
                        options.timeout = this._timeout;
                    }

                    return fetch(finalUrl, options);
                },

                html: function(encoding) {
                    return this._execute().html(encoding);
                },

                string: function(encoding) {
                    return this._execute().text(encoding);
                },

                text: function(encoding) {
                    return this._execute().text(encoding);
                },

                json: function() {
                    return this._execute().json();
                },

                table: function() {
                    return this._execute().json();
                },

                code: function() {
                    return this._execute().status;
                },

                status: function() {
                    return this._execute().status;
                },

                base64: function() {
                    return this._execute().base64();
                }
            };
            return req;
        },

        get: function(url) {
            return this._request("GET", url);
        },

        post: function(url) {
            return this._request("POST", url);
        },

        request: function(methodOrUrl, url) {
            if (url !== undefined) {
                return this._request(methodOrUrl, url);
            } else {
                return this._request("GET", methodOrUrl);
            }
        },

        head: function(url) {
            return this._request("HEAD", url);
        },

        put: function(url) {
            return this._request("PUT", url);
        },

        delete: function(url) {
            return this._request("DELETE", url);
        },

        patch: function(url) {
            return this._request("PATCH", url);
        }
    };
    """
}
