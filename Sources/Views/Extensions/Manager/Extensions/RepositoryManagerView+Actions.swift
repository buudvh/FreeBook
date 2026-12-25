import SwiftUI

extension RepositoryManagerView {
    /// Lỗi của một lượt cài/cập nhật: "Cập nhật tất cả" gom lại để báo một lần.
    typealias InstallFailure = ExtensionCatalogInstaller.Failure

    /// Cài/cập nhật một tiện ích của kho. Thất bại ⇒ trả lỗi (câu báo đã gán vào `errorMessage`); xong ⇒ `nil`.
    @discardableResult
    internal func installExtensionAsync(_ ext: Extension) async -> InstallFailure? {
        await MainActor.run { errorMessage = "" }
        let failure = await ExtensionCatalogInstaller.install(ext)
        if let failure {
            await MainActor.run { errorMessage = failure.message }
        }
        return failure
    }

    internal func updateAllExtensions() {
        let targets = updatableExtensions
        guard !targets.isEmpty, !isUpdatingAll else { return }

        isUpdatingAll = true
        statusMessage = "Đang cập nhật \(targets.count) tiện ích..."

        Task {
            // Mỗi lượt cài xoá `errorMessage` lúc bắt đầu ⇒ gom lỗi lại, báo một lần ở cuối.
            var failures: [InstallFailure] = []
            for ext in targets {
                if let failure = await installExtensionAsync(ext) {
                    failures.append(failure)
                }
            }
            let updatedCount = targets.count - failures.count
            let failedCount = failures.count
            let summary = failures.isEmpty ? nil : updateAllErrorMessage(failures)
            await MainActor.run {
                isUpdatingAll = false
                statusMessage = "Đã cập nhật \(updatedCount)/\(targets.count) tiện ích."
                if let summary { errorMessage = summary }
                // Toast (1.3.748): dòng chữ trên chỉ thấy khi còn đứng ở trang này (không ở trang con, sheet, tab khác).
                ToastManager.shared.show(
                    message: failedCount == 0
                        ? "Đã cập nhật \(updatedCount) tiện ích"
                        : "Đã cập nhật \(updatedCount)/\(targets.count) tiện ích, \(failedCount) lỗi",
                    type: failedCount == 0 ? .success : .error
                )
            }
        }
    }

    /// Một lỗi ⇒ giữ câu chi tiết; nhiều lỗi ⇒ chỉ liệt kê tên theo lý do cho gọn.
    private func updateAllErrorMessage(_ failures: [InstallFailure]) -> String {
        guard failures.count > 1 else { return failures.first?.message ?? "" }
        let unsupported = failures.filter(\.isUnsupportedFormat).map(\.name)
        let others = failures.filter { !$0.isUnsupportedFormat }.map(\.name)
        var parts: [String] = []
        if !unsupported.isEmpty {
            parts.append("Định dạng mã hoá mới, Tàng Công Các chưa đọc được: \(unsupported.joined(separator: ", ")).")
        }
        if !others.isEmpty {
            parts.append("Lỗi cập nhật: \(others.joined(separator: ", ")).")
        }
        if failures.allSatisfy(\.keptInstalledCopy) {
            parts.append("Bản đang cài vẫn giữ nguyên.")
        }
        return parts.joined(separator: " ")
    }

    /// Gỡ = **xoá sạch**: thư mục, bản ghi (cấu hình, ghim, lần dùng) và localStorage. Tiện ích của kho vẫn
    /// hiện lại trong catalog (từ cache registry) với nút Tải về; tiện ích import zip thì mất hẳn.
    @MainActor
    internal func uninstallExtension(_ ext: Extension) {
        guard ext.isInstalled else { return }
        let name = ext.name
        switch ExtensionTransactionCoordinator.shared.uninstallExtension(packageId: ext.packageId) {
        case .success:
            AppLogger.shared.log("🧹 [ExtManager] Đã gỡ tiện ích: \(name)")
        case .failure(let err):
            errorMessage = "Lỗi gỡ tiện ích \(name): \(err.localizedDescription)"
        }
    }

    /// Xoá bản ghi đã cài mà thư mục mất `plugin.json`. Gọi khi mở màn hình quản lý.
    @MainActor
    internal func auditInstalledExtensions() {
        switch ExtensionTransactionCoordinator.shared.auditInstalledExtensions() {
        case .success(let removed):
            // Audit có thể gỡ cả bản ghi nguồn Legado mất `plugin.json` ⇒ danh sách tab Legado phải đọc lại.
            if removed > 0 { LegadoSourceRepository.shared.reload() }
        case .failure(let err):
            errorMessage = "Lỗi dọn tiện ích: \(err.localizedDescription)"
        }
    }

    /// Chỉ gỡ tiện ích JavaScript — nguồn Legado có lệnh xoá riêng ở tab "Nguồn Legado".
    @MainActor
    internal func uninstallAllExtensions() {
        for ext in library.installed where !LegadoSourcePolicy.isLegado(ext) {
            uninstallExtension(ext)
        }
    }

    /// Nhãn loại trên dòng kho — dùng chung nhóm với bộ lọc (`ExtensionFilterGroups`), không so giá trị thô.
    internal func translateType(_ type: String) -> String {
        ExtensionFilterGroups.typeGroupLabel(ExtensionFilterGroups.typeGroup(for: type))
    }

    /// Icon dự phòng (khi tiện ích chưa có ảnh) theo nhóm thể loại.
    internal func typeIcon(_ type: String) -> String {
        ExtensionFilterGroups.typeGroupSymbol(ExtensionFilterGroups.typeGroup(for: type))
    }

    /// Cờ theo nhóm ngôn ngữ (so tiền tố sau chuẩn hoá: `global` → 🇺🇸, `ja_JP` → 🇯🇵, `kr_KR` → 🇰🇷).
    internal func getFlagEmoji(_ locale: String) -> String {
        ExtensionFilterGroups.localeGroupFlag(ExtensionFilterGroups.localeGroup(for: locale))
    }
}
