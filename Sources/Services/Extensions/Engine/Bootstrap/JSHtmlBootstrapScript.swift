import Foundation

/// Phần JS của `Html` (hợp đồng tiện ích, mục "HTML Parsing"), `JSExecutor` nạp ngay sau khi đăng ký `Html`:
/// - `String(phầnTử)`, `"" + phầnTử`, template literal = `phầnTử.html()` (hợp đồng); document cũng `html()`; danh sách
///   = `danhSách.outerHtml()` native (từng phần tử nối `"\n"` như `Elements.toString()` của jsoup) — gọi qua cầu nối
///   **một** lần, vì `els == ''` của `$.Q(doc, 'body')` tuần tự hoá cả body. Trước đó ra chuỗi wrapper
///   `[object …]`. `els == ''` (helper `$.Q` / `$.QA` hay dùng) vẫn đúng: danh sách rỗng ⇒ `""`, có phần tử ⇒ khác rỗng.
/// - `Elements.forEach` / `map(callback(el, i, coll), thisArg?)` chạy bằng JS trên `size()` / `get(i)` ⇒ lỗi ném trong
///   callback lan ra `try/catch` của tiện ích như JS thường; `map` trả mảng JS. Bản Swift cũ gọi callback qua
///   `JSValue.call`: lỗi bị `exceptionHandler` của executor nuốt, vòng lặp chạy tiếp (`forEach` bỏ qua phần tử lỗi,
///   `map` ghi `undefined`), script "thành công" với dữ liệu thiếu.
///
/// JavaScriptCore dựng **một** prototype cho mỗi lớp Swift xuất qua `JSExport` trong mỗi context ⇒ lấy prototype từ
/// đối tượng mẫu rồi gắn hàm. Context chỉ giữ yếu prototype đó (hết đối tượng nào dùng thì có thể dựng lại, mất hàm
/// đã gắn) ⇒ giữ chặt cả ba ở biến toàn cục ẩn `__htmlPrototypes`.
enum JSHtmlBootstrapScript {
    static let source = #"""
    (function (global) {
        var doc = Html.parse("");
        var list = doc.select("html");
        var protos = {
            document: Object.getPrototypeOf(doc),
            elements: Object.getPrototypeOf(list),
            element: Object.getPrototypeOf(list.first())
        };
        var define = function (proto, name, fn) {
            Object.defineProperty(proto, name, { value: fn, writable: true, configurable: true, enumerable: false });
        };
        Object.defineProperty(global, "__htmlPrototypes", { value: protos });
        // forEach / map trước: Swift không còn bản dự phòng. toString hỏng thì chỉ mất toString.
        define(protos.elements, "forEach", function (callback, thisArg) {
            for (var i = 0, n = this.size(); i < n; i++) { callback.call(thisArg, this.get(i), i, this); }
        });
        define(protos.elements, "map", function (callback, thisArg) {
            var result = [];
            for (var i = 0, n = this.size(); i < n; i++) { result.push(callback.call(thisArg, this.get(i), i, this)); }
            return result;
        });
        // Lỗi gom lại ném một lần ở cuối (chưa có `console` lúc này) ⇒ `exceptionHandler` của executor ghi log ❌.
        var failed = [];
        var html = function () { return this.html(); };
        var outer = function () { return this.outerHtml(); };
        [["document", html], ["element", html], ["elements", outer]].forEach(function (item) {
            try { define(protos[item[0]], "toString", item[1]); } catch (e) { failed.push(item[0] + ".toString: " + e); }
        });
        if (failed.length) { throw new Error("Html bootstrap — " + failed.join("; ")); }
    })(this);
    """#
}
