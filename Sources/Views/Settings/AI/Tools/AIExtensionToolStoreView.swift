import SwiftUI

/// Tiện ích công cụ có trong các kho đã thêm mà máy chưa cài.
struct AIExtensionToolStoreView: View {
    @State private var installing: Set<String> = []
    @AppStorage(RepositoryFilterPolicy.includeNsfwDefaultsKey) private var includeNsfw = false

    var body: some View {
        // Danh mục là `@Observable`: cài xong thì hàng tự biến mất khỏi đây và hiện ở trang trước.
        let available = RepositoryFilterPolicy.applyNsfwFilter(
            ExtensionLibraryRepository.shared.catalog.filter { !$0.isInstalled && AIExtensionToolManifest.isToolExtension($0) },
            includeNsfw: includeNsfw
        )
        Form { Group {
            Section {
                if available.isEmpty {
                    Text("Các kho đã thêm không còn tiện ích công cụ nào chưa cài.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                } else {
                    ForEach(available) { row($0) }
                }
            } footer: {
                Text("Thêm kho và làm mới danh sách ở Quản lý tiện ích.")
            }
        }.glassSheetRows() }
        .backPageTitle("Thêm công cụ")
    }

    private func row(_ ext: Extension) -> some View {
        HStack(spacing: 12) {
            ExtensionIconView(localPath: "", iconUrl: ext.iconUrl, size: 36, packageId: ext.packageId)
            VStack(alignment: .leading, spacing: 2) {
                Text(ext.name).lineLimit(1)
                Text((ext.desc ?? "").cleanHTML())
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            ZStack {
                ProgressView().opacity(installing.contains(ext.packageId) ? 1 : 0)
                Button("Cài") { install(ext) }
                    .buttonStyle(.borderless)
                    .opacity(installing.contains(ext.packageId) ? 0 : 1)
            }
        }
    }

    private func install(_ ext: Extension) {
        guard installing.insert(ext.packageId).inserted else { return }
        Task { @MainActor in
            defer { installing.remove(ext.packageId) }
            if let failure = await ExtensionCatalogInstaller.install(ext) {
                ToastManager.shared.show(message: failure.message, type: .error)
            } else {
                ToastManager.shared.show(message: "Đã cài \(ext.name)", type: .success)
            }
        }
    }
}
