import SwiftUI

/// Công cụ cho AI, quyền, và Chạy thử của một tiện ích loại `tool` (mockup
/// https://claude.ai/artifact/JhnUXQHsi9sEDPBREPKe3D khung 2, 7). Ghi ngay vào `AIExtensionToolStore`.
struct ExtensionToolSections: View {
    let packageId: String
    let manifest: AIExtensionToolManifest
    /// Ghi ngay cấu hình đang chờ debounce trước khi chạy thử.
    let flushPendingConfig: () -> Void

    @State private var activeNames: Set<String> = []
    @State private var preferences = AIExtensionToolPreferences()

    var body: some View {
        Section {
            ForEach(manifest.tools) { tool in
                Toggle(isOn: toolBinding(tool)) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(tool.title)
                        Text("\"\(tool.description)\"")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                        if tool.sends {
                            Text("Gửi ra ngoài app, hỏi lại trước mỗi lần chạy")
                                .font(.footnote)
                                .foregroundColor(.orange)
                        }
                    }
                }
            }
        } header: {
            Text("Công cụ cho AI")
        } footer: {
            Text("Chữ trong ngoặc kép là mô tả AI đọc để biết khi nào nên dùng.")
        }
        .onAppear(perform: reload)
        .onReceive(NotificationCenter.default.publisher(for: AIExtensionToolStore.didChangeNotification)) { _ in reload() }

        if !manifest.needs.isEmpty {
            Section {
                ForEach(manifest.needs) { need in
                    Toggle(isOn: needBinding(need)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(need.title)
                            Text(need.detail)
                                .font(.footnote)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            } header: {
                SectionHelpHeader("Tiện ích này được dùng", paragraphs: [
                    "Tắt mục nào thì app không đưa thứ đó cho tiện ích. Tắt **Mạng** thì tiện ích không mở được trang web nào.",
                    "Tiện ích không bao giờ nhận được API key của AI, đoạn chat, hay nội dung các chương sau chương đang đọc."
                ])
            }
        }

        ExtensionToolTrialSection(tools: manifest.tools, flushPendingConfig: flushPendingConfig)
    }

    private func toolBinding(_ tool: AIExtensionTool) -> Binding<Bool> {
        Binding(
            get: { activeNames.contains(tool.name) },
            set: { isOn in
                if !AIExtensionToolCatalog.setTool(tool.name, isOn: isOn, packageId: packageId) {
                    ToastManager.shared.show(message: AIExtensionToolsView.fullMessage, type: .error)
                }
                reload()
            }
        )
    }

    private func needBinding(_ need: AIExtensionToolNeed) -> Binding<Bool> {
        Binding(
            get: { preferences.allows(need, in: manifest) },
            set: { isOn in
                AIExtensionToolStore.shared.update(packageId: packageId) { $0.needs[need.rawValue] = isOn }
                reload()
            }
        )
    }

    private func reload() {
        preferences = AIExtensionToolStore.shared.preferences(packageId: packageId)
        activeNames = Set(AIExtensionToolCatalog.entries().first { $0.id == packageId }?.activeTools.map(\.name) ?? [])
    }
}
