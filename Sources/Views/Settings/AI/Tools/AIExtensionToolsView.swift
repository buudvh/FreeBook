import SwiftUI

/// Trang **Công cụ AI**: tiện ích loại `tool` đã cài, bật / tắt từng tiện ích (mockup
/// https://claude.ai/artifact/JhnUXQHsi9sEDPBREPKe3D khung 1, 6). Chi tiết từng công cụ và quyền ở màn Cấu hình tiện ích.
struct AIExtensionToolsView: View {
    let isPresentedAsSheet: Bool
    /// Provider và model đang chọn trong đoạn chat; `nil` (mở từ Cài đặt AI) ⇒ theo provider mặc định.
    var chatProfileId: String? = nil
    var chatModel: String? = nil

    @State private var entries = AIExtensionToolCatalog.entries()
    /// Chỗ mở màn Cấu hình ở gốc sheet (Công cụ AI, Cài đặt AI); `nil` (mở từ tab Cài đặt) ⇒ tự mở qua `configuring`.
    @Environment(\.extensionConfigPresenter) private var configPresenter
    @State private var configuring: Extension?
    /// Model đang chọn có gọi được công cụ không; đổi nền thì kiểm lại.
    @State private var isRejected = false
    @State private var settings = AISettingsStore.shared.loadConfiguration()

    var body: some View {
        Form { Group {
            modelSection
            Section {
                if entries.isEmpty {
                    Text("Chưa cài tiện ích công cụ nào. Cài thêm để AI tìm trên web, tra cứu, tính toán…")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                } else {
                    ForEach(entries) { row($0) }
                }
            } header: {
                SectionHelpHeader("Tiện ích công cụ", paragraphs: [
                    "Mỗi công cụ đang bật được gửi kèm **mọi** lần gọi AI, nên tối đa \(AIExtensionToolCatalog.maxActiveTools) công cụ cùng lúc.",
                    "AI chỉ gọi công cụ tối đa \(AISourceSession.maxExtensionToolCalls) lần mỗi câu hỏi. Câu trả lời đã dùng công cụ thì mọi đề xuất sửa dữ liệu đều chờ duyệt.",
                    "Chạm vào tiện ích để xem từng công cụ, quyền và chạy thử."
                ])
            } footer: {
                if !entries.isEmpty { Text(summary) }
            }
            Section {
                NavigationLink {
                    AIExtensionToolStoreView()
                } label: {
                    Label("Tìm thêm tiện ích công cụ", systemImage: "plus.circle")
                }
            }
        }.glassSheetRows() }
        .pageTitle("Công cụ AI", style: isPresentedAsSheet ? .leading : .centered)
        .extensionConfigSheet(item: $configuring, onDismiss: reload)
        .onAppear(perform: reload)
        .task { isRejected = await AIAgentRunner.shared.rejectsTools(config) }
        .onReceive(NotificationCenter.default.publisher(for: AIExtensionToolStore.didChangeNotification)) { _ in reload() }
        .onChange(of: ExtensionLibraryRepository.shared.installed.count) { _, _ in reload() }
    }

    // MARK: - Model

    /// Cấu hình mà câu hỏi thật sự dùng, tính như lúc gửi (`ReaderAIFullScreenView+Send`).
    private var config: AIConfiguration {
        var config = settings
        guard let chatProfileId, config.profiles.contains(where: { $0.id == chatProfileId }) else { return config }
        config.activeProfileId = chatProfileId
        if let chatModel { config.selectedModel = chatModel }
        return config
    }

    private var modelSection: some View {
        let profile = config.activeProfile
        let isWeb = profile.isGeminiWeb || profile.isGoogleAIMode || profile.isChatGPTWeb
        let works = !isWeb && !isRejected
        return Section {
            HStack(spacing: 12) {
                Image(systemName: works ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundColor(works ? .green : .orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(works ? "Model này gọi được công cụ" : "Model này không gọi được công cụ")
                    Text(isWeb ? "\(profile.name) chạy bằng trang web, hãy dùng provider có API key" : "\(profile.name), \(config.selectedModel)")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    // MARK: - Danh sách

    private func row(_ entry: AIExtensionToolCatalog.Entry) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 12) {
                ExtensionIconView(localPath: entry.ext.localPath, iconUrl: entry.ext.iconUrl, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.ext.name).lineLimit(1)
                    Text(detail(of: entry))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .onTapGesture { configure(entry.ext) }
            .accessibilityAddTraits(.isButton)
            Toggle("Bật \(entry.ext.name)", isOn: binding(entry)).labelsHidden()
        }
    }

    private func configure(_ ext: Extension) {
        if let configPresenter { configPresenter.present(ext, reload) } else { configuring = ext }
    }

    private func detail(of entry: AIExtensionToolCatalog.Entry) -> String {
        let manifest = entry.manifest
        var parts = ["\(manifest.tools.count) công cụ"]
        if manifest.tools.contains(where: \.sends) { parts.append("gửi ra ngoài") }
        else if entry.preferences.allows(.network, in: manifest) { parts.append("dùng mạng") }
        else { parts.append("chạy trong máy") }
        if entry.preferences.allows(.chapter, in: manifest) { parts.append("đọc chương") }
        return parts.joined(separator: ", ")
    }

    private func binding(_ entry: AIExtensionToolCatalog.Entry) -> Binding<Bool> {
        Binding(
            get: { entry.isOn },
            set: { isOn in
                guard AIExtensionToolCatalog.setOn(isOn, packageId: entry.id) else {
                    ToastManager.shared.show(message: Self.fullMessage, type: .error)
                    reload()
                    return
                }
                reload()
            }
        )
    }

    static let fullMessage = "Đã đủ \(AIExtensionToolCatalog.maxActiveTools) công cụ, tắt bớt rồi bật lại"

    private var summary: String {
        let tools = entries.flatMap(\.activeTools)
        guard !tools.isEmpty else { return "Chưa bật công cụ nào. Công cụ có sẵn của app luôn bật." }
        return "Đang bật \(tools.count) công cụ, thêm khoảng \(AIExtensionToolCatalog.estimatedTokens(tools)) token mỗi lần gọi AI "
            + "(ước tính). Công cụ có sẵn của app luôn bật."
    }

    private func reload() {
        entries = AIExtensionToolCatalog.entries()
        settings = AISettingsStore.shared.loadConfiguration()
    }
}
