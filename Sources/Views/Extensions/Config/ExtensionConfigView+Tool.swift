import SwiftUI

/// Các nhóm riêng của tiện ích **loại `tool`** trên màn Cấu hình tiện ích (`ExtensionToolSections`).
extension ExtensionConfigView {
    internal var isToolExtension: Bool {
        AIExtensionToolManifest.isToolExtension(current)
    }

    @ViewBuilder
    internal var toolSections: some View {
        if current.isInstalled, isToolExtension {
            if let manifest = AIExtensionToolManifest.load(current) {
                ExtensionToolSections(packageId: ext.packageId, manifest: manifest) { flushPendingConfigSave() }
            } else {
                Section {
                    Text("Tiện ích này không khai công cụ nào hợp lệ trong plugin.json.")
                        .font(.footnote)
                        .foregroundColor(.red)
                }
            }
        }
    }
}
