import Foundation
import JavaScriptCore

/// Giới hạn của script công cụ AI (tiện ích loại `tool`), áp **trước** khi nạp script.
///
/// - Không bao giờ mở được trình duyệt có giao diện: công cụ chạy theo ý AI, người đọc chỉ thấy trang khi tự bấm.
/// - Không khai / không bật `network` ⇒ `fetch` luôn trả 403 và trình duyệt ẩn không tạo được trang. Thay ngay khối native,
///   nên `Http`, `load`, `Script` hay code tự gọi `_native…` đều không vòng qua được.
extension JSExecutor {
    func restrictForTool(allowsNetwork: Bool) {
        let blockedBrowser: @convention(block) (String, String) -> Void = { _, _ in
            AppLogger.shared.log("⚠️ [AITool] Công cụ không được tự mở trình duyệt, bỏ qua")
        }
        context.setObject(blockedBrowser, forKeyedSubscript: "_nativeBrowserNewVisible" as NSCopying & NSObjectProtocol)
        guard !allowsNetwork else { return }

        let blockedFetch: @convention(block) (String, JSValue?) -> [String: Any] = { _, _ in
            [
                "html": "", "raw": "", "status": 403, "statusText": "Tiện ích chưa được phép dùng mạng",
                "headers": [String: String](), "url": ""
            ]
        }
        context.setObject(blockedFetch, forKeyedSubscript: "_nativeSyncFetch" as NSCopying & NSObjectProtocol)
        let blockedHiddenBrowser: @convention(block) (String) -> Void = { _ in }
        context.setObject(blockedHiddenBrowser, forKeyedSubscript: "_nativeBrowserNew" as NSCopying & NSObjectProtocol)
    }
}
