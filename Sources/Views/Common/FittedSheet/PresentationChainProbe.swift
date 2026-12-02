import UIKit

/// Log chẩn đoán **chuỗi màn đang trình bày** quanh lượt mở / đóng một sheet đo trước chồng lên màn đã được trình bày
/// (1.3.1204 — anh Bửu: mở rồi đóng màn Quản lý tiền tố, hậu tố hay màn Thêm / Sửa của hàng Tiền / Hậu từ màn Sửa từ ⇒
/// header màn duyệt Lọc name local "bị trong suốt", tiêu đề + nút đè lên header Reader phía sau). Log máy 2026-12-02 không
/// đủ để chốt nguyên nhân (đầu dò header chỉ ghi lúc màn hiện ra), nên mỗi lượt ghi một dòng `🧭 [PresentChain]`: từ gốc
/// cửa sổ theo `presentedViewController`, mỗi màn = tên type rút gọn · kiểu trình bày · có trong cửa sổ không · khung thật
/// trong cửa sổ (đã tính mọi transform) · độ mờ nền / alpha khi khác thường. Màn toàn màn lệch khung, nền mất, hay màn bên
/// dưới màn toàn màn lại vào cửa sổ ⇒ thấy ngay. Chỉ ghi khi bật Ghi log (dòng thường, không `❌`).
enum PresentationChainProbe {
    private static let maxTypeNameLength = 26

    /// Ghi chuỗi màn của `window` cho sheet `key` ở thời điểm `event`.
    @MainActor
    static func log(_ event: String, key: String, window: UIWindow?) {
        guard let window else { return }
        var parts: [String] = []
        var current = window.rootViewController
        var index = 0
        while let controller = current {
            parts.append("#\(index) " + describe(controller))
            current = controller.presentedViewController
            index += 1
        }
        let summary = parts.isEmpty ? "không có màn" : parts.joined(separator: " | ")
        AppLogger.shared.log("🧭 [PresentChain] \(key) \(event): \(summary) · cửa sổ \(window.subviews.count) view con")
    }

    /// Ghi ngay rồi ghi lại sau `delay` (trạng thái đã ổn định sau hiệu ứng).
    @MainActor
    static func logNowAndLater(_ event: String, key: String, window: UIWindow?, delay: TimeInterval = 0.4) {
        guard let window else { return }
        log(event, key: key, window: window)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak window] in
            MainActor.assumeIsolated {
                log(event + " +\(Int(delay * 1000)) ms", key: key, window: window)
            }
        }
    }

    @MainActor
    private static func describe(_ controller: UIViewController) -> String {
        var name = String(describing: type(of: controller))
        if let generic = name.firstIndex(of: "<") { name = String(name[..<generic]) }
        if name.count > maxTypeNameLength { name = String(name.prefix(maxTypeNameLength)) }
        var text = "\(name) \(styleName(controller.modalPresentationStyle))"
        guard controller.isViewLoaded else { return text + " chưa có view" }
        let view = controller.view!
        guard view.window != nil else { return text + " ngoài cửa sổ" }
        let frame = view.convert(view.bounds, to: nil)
        text += " y\(Int(frame.minY)) h\(Int(frame.height))"
        if abs(frame.minX) > 0.5 || abs(frame.width - (view.window?.bounds.width ?? frame.width)) > 0.5 {
            text += " x\(Int(frame.minX)) w\(Int(frame.width))"
        }
        if let background = view.backgroundColor {
            text += String(format: " nền%.2f", background.cgColor.alpha)
        } else {
            text += " nền-"
        }
        if view.alpha < 0.999 { text += String(format: " alpha%.2f", view.alpha) }
        if view.isHidden { text += " ẩn" }
        if controller.isBeingPresented { text += " đang mở" }
        if controller.isBeingDismissed { text += " đang đóng" }
        return text
    }

    private static func styleName(_ style: UIModalPresentationStyle) -> String {
        switch style {
        case .fullScreen: return "full"
        case .overFullScreen: return "overFull"
        case .pageSheet: return "page"
        case .formSheet: return "form"
        case .custom: return "custom"
        case .overCurrentContext: return "overCtx"
        case .currentContext: return "ctx"
        case .popover: return "popover"
        case .automatic: return "auto"
        case .none: return "none"
        @unknown default: return "?\(style.rawValue)"
        }
    }
}
