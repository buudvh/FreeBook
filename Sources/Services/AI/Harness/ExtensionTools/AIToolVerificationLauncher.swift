import Foundation

/// Mở trang đang đòi xác minh của một công cụ trong trình duyệt bypass (cùng mẫu `GoogleAIModeVerificationLauncher`). Kho
/// cookie chung với trình duyệt ẩn của tiện ích ⇒ giải xong là lần tìm sau dùng được ngay. Chỉ mở khi người đọc bấm.
@MainActor
final class AIToolVerificationLauncher {
    static let shared = AIToolVerificationLauncher()

    private var loaders: [String: VisibleWebViewLoader] = [:]

    private init() {}

    func open(_ verification: AIExtensionToolOutput.Verification) {
        guard let url = URL(string: verification.url) else { return }
        let tabId = "ai-tool-verify-\(url.host ?? "")"
        if loaders[tabId] == nil {
            let loader = VisibleWebViewLoader(id: tabId, title: verification.title)
            loader.onClose = { [weak self] in self?.loaders[tabId] = nil }
            loaders[tabId] = loader
            AppLogger.shared.log("🧰 [AITool] Mở trang xác minh \(url.host ?? "")")
            loader.loadAsync(url: url)
        }
        // `loadAsync` thêm tab ở lượt main kế tiếp; `selectTab` xếp sau nó ⇒ luôn mở toàn màn hình.
        DispatchQueue.main.async { VisibleBrowserTabManager.shared.selectTab(id: tabId) }
    }
}
