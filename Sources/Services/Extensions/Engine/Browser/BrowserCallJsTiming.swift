import Foundation

/// Luật thời gian của `browser.callJs(script, waitTime)` — dùng chung cho browser ẩn (`WebViewLoader`) và browser hiện
/// (`VisibleWebViewLoader`).
///
/// Hợp đồng tiện ích (`extension-api.md`, mục Browser): `waitTime` là thời gian chờ **tối đa** cho kết quả, không phải
/// khoảng nghỉ — `callJs` phải trả về chuỗi, và chỉ khi kết quả **không phải chuỗi** thì trên Android lời gọi mới treo tới
/// hết `waitTime`. Trước 1.3.1350 app luôn chờ đủ `waitTime` **sau** khi lệnh chạy xong: tiện ích ChillAudio TTS hỏi trang
/// "xong chưa" bằng `callJs(…, 1000)` rồi đọc lỗi `callJs(…, 2000)` và âm thanh `callJs(…, 5000)` ⇒ mỗi câu đội thêm
/// ~7 giây chờ cứng, quá hạn 8 giây của TTS online nên không lần nào đọc được (log anh Bửu 2026-12-16).
///
/// Giờ: kết quả là chuỗi ⇒ trả ngay. Không phải chuỗi (`undefined` của lệnh bấm nút, phần tử DOM, số, lỗi) ⇒ vẫn chờ hết
/// `waitTime` như trước — giữ đúng kiểu "bấm rồi chờ trang chạy" mà nhiều tiện ích dựa vào (vd `appendChild(div)` rồi
/// `browser.html()`).
enum BrowserCallJsTiming {
    /// `true` ⇒ giữ kết quả tới hết `waitTime` rồi mới trả.
    static func holdsResult(_ result: Any?, waitTime: TimeInterval) -> Bool {
        waitTime > 0 && !(result is String)
    }
}
