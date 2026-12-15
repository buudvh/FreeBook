import SwiftUI

/// Nút **"Bật DNS mã hoá cho nguồn này rồi thử lại"** ở khối lỗi tải nội dung từ nguồn (danh sách, chi tiết, chương),
/// đặt dưới hàng "Thử lại" / "Mở link lỗi".
///
/// Chỉ hiện khi: lỗi là lỗi tra tên miền (`SourceErrorLink.isHostLookupFailure` — -1003 không tìm thấy máy chủ / -1006
/// tra DNS lỗi, kể cả qua `fetch` của script), biết nguồn (`packageId`) và nguồn còn cài, nguồn **chưa** bật cờ DNS mã hoá
/// riêng, và công tắc chung "Bật cho cả app" đang tắt (bật chung thì cả app đã đi DNS mã hoá).
///
/// Bấm ⇒ bật cờ riêng của nguồn (`ExtensionEncryptedDNSToggle.save` — cùng đường với công tắc ở Cấu hình tiện ích, báo
/// `EncryptedDNSRepository.sourcesDidChange`) rồi gọi `onRetry` (đúng "Thử lại" của màn). Cờ riêng **không** cần công
/// tắc chung: `EncryptedDNSRepository.isNeeded` = chung **hoặc** có nguồn bật cờ, và lần làm mới không phải lúc mở app
/// định tuyến máy chủ ngay (`route(resolver)`) + bật proxy nội bộ; `fetch` chạy ngoài main chờ proxy sẵn cổng.
struct EncryptedDNSRetryButton: View {
    static let title = "Bật DNS mã hoá cho nguồn này rồi thử lại"

    let link: SourceErrorLink?
    let packageId: String?
    /// `.capsule` cho khối lỗi trên nền tối (truyện tranh, phim); còn lại `.bordered`. `.icon` vẽ như `.bordered`.
    var style: ErrorLinkButton.Style = .bordered
    let onRetry: () -> Void

    @AppStorage(EncryptedDNSPolicy.enabledKey) private var globalEnabled = EncryptedDNSPolicy.defaultEnabled

    var body: some View {
        if link?.isHostLookupFailure == true, !globalEnabled, let packageId, !packageId.isEmpty,
           let ext = ExtensionLibraryRepository.shared.installedExtension(packageId: packageId),
           ext.encryptedDNSEnabled != true {
            button(name: ext.name, packageId: packageId)
        }
    }

    @ViewBuilder
    private func button(name: String, packageId: String) -> some View {
        let action = { MainActor.assumeIsolated { enableAndRetry(name: name, packageId: packageId) } }
        let label = Label(Self.title, systemImage: "lock.shield")
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        switch style {
        case .capsule:
            Button(action: action) {
                label
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .frame(minHeight: 38)
                    .background(Color.white.opacity(0.16), in: Capsule())
                    .foregroundStyle(Color.white)
            }
            .buttonStyle(.plain)
        case .bordered, .icon:
            Button(action: action) { label }
                .buttonStyle(.bordered)
        }
    }

    @MainActor
    private func enableAndRetry(name: String, packageId: String) {
        guard ExtensionEncryptedDNSToggle.save(packageId: packageId, name: name, true) else { return }
        ToastManager.shared.show(message: "Đã bật DNS mã hoá cho \(name) — đang thử lại…", type: .info)
        onRetry()
    }
}
