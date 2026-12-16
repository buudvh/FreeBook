import Foundation
import JavaScriptCore

/// Cầu nối lưu trữ của extension (`localStorage`, `cacheStorage`, `localConfig`, `localCookie`). Polyfill JS chuyển
/// nguyên văn từ `JSExecutor.swift` (1.3.481); block `_nativeStorage*` vẫn cài trong `JSExecutor`, block `_nativeCache*`
/// cài ở `installCacheStorage(in:namespace:)`.
/// `localCookie` gọi `_nativeCookieGet`/`_nativeCookieSet` (`JSExecutor+Cookie`): cookie thật của tên miền `source` trong
/// kho mà `fetch` dùng, không còn là biến JS rỗng mỗi lượt.
///
/// - `cacheStorage`: kho RAM dùng chung toàn app theo tiện ích (`ExtensionCacheStorageStore`) — trước là object JS
///   trong context nên detail ghi thì toc / chap (executor khác) đọc ra `null`. Chưa có ⇒ `null` (giá trị `""` vẫn
///   đọc ra `""`, khác `localStorage`).
/// - `localConfig.getItem(key, defaultValue)` / `get(key, defaultValue)`: giá trị tiêm `_injectedConfigs` (cấu hình
///   tĩnh + giá trị người dùng đã lưu — hợp đồng nói không đọc giá trị tĩnh, nhưng tiện ích đang dựa vào) ⇒ không có
///   thì `defaultValue` nếu được truyền (khác `undefined`), không thì `null`. Bản cũ bỏ qua tham số thứ hai và rơi về
///   `this[key]` (`getItem("get")` trả về một hàm).
enum JSExtensionStorageBridge {
    /// Chuỗi JS dựng các API lưu trữ.
    static let bootstrap = """
    var localStorage = {
        getItem: function(key) {
            var val = _nativeStorageGet(String(key));
            return val !== "" ? val : null;
        },
        setItem: function(key, val) {
            _nativeStorageSet(String(key), String(val !== null && val !== undefined ? val : ""));
        },
        removeItem: function(key) {
            _nativeStorageRemove(String(key));
        },
        clear: function() {
            _nativeStorageClear();
        }
    };

    var cacheStorage = {
        getItem: function(key) {
            var val = _nativeCacheGet(String(key));
            return val === undefined || val === null ? null : val;
        },
        setItem: function(key, val) {
            _nativeCacheSet(String(key), String(val !== null && val !== undefined ? val : ""));
        },
        removeItem: function(key) {
            _nativeCacheRemove(String(key));
        },
        clear: function() {
            _nativeCacheClear();
        }
    };

    var localConfig = {
        getItem: function(key, defaultValue) {
            var name = String(key);
            if (typeof _injectedConfigs !== 'undefined' && _injectedConfigs && Object.prototype.hasOwnProperty.call(_injectedConfigs, name)) {
                return _injectedConfigs[name];
            }
            return defaultValue !== undefined ? defaultValue : null;
        },
        get: function(key, defaultValue) {
            return localConfig.getItem(key, defaultValue);
        }
    };

    var localCookie = {
        setCookie: function(cookieStr) {
            _nativeCookieSet(String(cookieStr || ""));
        },
        getCookie: function(url) {
            return _nativeCookieGet(url ? String(url) : "");
        }
    };
    """

    /// Block `_nativeCache*` của `cacheStorage`, cùng `namespace` với `localStorage` của executor. Chưa có khoá ⇒ block
    /// trả `nil` (JS nhận `undefined`, polyfill đổi thành `null`).
    static func installCacheStorage(in context: JSContext, namespace: String) {
        let store = ExtensionCacheStorageStore.shared
        let getBlock: @convention(block) (String) -> String? = { key in
            store.value(namespace: namespace, key: key)
        }
        let setBlock: @convention(block) (String, String) -> Void = { key, value in
            store.setValue(value, namespace: namespace, key: key)
        }
        let removeBlock: @convention(block) (String) -> Void = { key in
            store.removeValue(namespace: namespace, key: key)
        }
        let clearBlock: @convention(block) () -> Void = {
            store.removeAll(namespace: namespace)
        }
        context.setObject(getBlock, forKeyedSubscript: "_nativeCacheGet" as NSCopying & NSObjectProtocol)
        context.setObject(setBlock, forKeyedSubscript: "_nativeCacheSet" as NSCopying & NSObjectProtocol)
        context.setObject(removeBlock, forKeyedSubscript: "_nativeCacheRemove" as NSCopying & NSObjectProtocol)
        context.setObject(clearBlock, forKeyedSubscript: "_nativeCacheClear" as NSCopying & NSObjectProtocol)
    }
}
