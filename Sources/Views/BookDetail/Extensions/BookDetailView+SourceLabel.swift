import Foundation

/// Chữ của chip nguồn ở đầu trang Chi tiết: luôn là **tên tiện ích**, tra theo mã tiện ích của truyện. Không hiện tên miền
/// (anh Bửu): nhiều tiện ích dùng chung một trang, có tiện ích lại đặt tên trùng địa chỉ trang nên dễ tưởng nhầm nguồn.
extension BookDetailView {
    internal var sourceLabel: String {
        let packageId = extensionPackageId.lowercased()
        if packageId == "local" || packageId.hasPrefix("local-") || localBook?.isLocalBook == true { return "Nhập từ file" }
        // `ext` gồm cả mục chưa cài của kho; không còn trong kho nào thì dùng tên lưu cùng truyện.
        if let ext, ext.isInstalled { return ext.name }
        for name in [ext?.name, localBook?.sourceName, sourceName] {
            if let name = ExtensionHostResolver.nonEmpty(name) { return "\(name) (đã gỡ)" }
        }
        return "Không xác định"
    }

    /// Trang đứng ở gốc `NavigationStack`, nơi trình bày tự đặt nút ‹: không dùng kiểu thanh `.editor` (nút tự đặt hiện thành hai).
    internal func asStackRoot() -> BookDetailView {
        var view = self
        view.isStackRoot = true
        return view
    }
}
