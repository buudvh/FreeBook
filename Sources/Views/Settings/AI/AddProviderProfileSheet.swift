import SwiftUI

/// Sheet modal thêm Option Provider mới với Picker chọn mẫu thông minh và nút Load Models từ API.
public struct AddProviderProfileSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let existingProfiles: [AIProviderProfile]
    public let onAddProfile: (AIProviderProfile) -> Void

    @State private var selectedTemplateKey: String = "gemini"
    @State private var name: String = "Google Gemini"
    @State private var baseURL: String = "https://generativelanguage.googleapis.com/v1beta/openai/"
    @State private var apiKey: String = ""
    @State private var apiFormat: String = "openai"
    @State private var modelList = AIModelList()

    public init(
        existingProfiles: [AIProviderProfile],
        onAddProfile: @escaping (AIProviderProfile) -> Void
    ) {
        self.existingProfiles = existingProfiles
        self.onAddProfile = onAddProfile
    }

    public var body: some View {
        NavigationStack {
            Form { Group {
                Section(header: Text("Mẫu Thiết Lập Nhanh")) {
                    Picker("Mẫu Provider", selection: $selectedTemplateKey) {
                        Section("Mẫu có sẵn (Built-in)") {
                            Text("Google Gemini").tag("gemini")
                            Text("Google Gemini (Web — đăng nhập)").tag("geminiWeb")
                            Text("Google Chế độ AI (không cần key)").tag("googleAIMode")
                            Text("ChatGPT Web (không cần key)").tag("chatgptWeb")
                            Text("OpenAI (API Key)").tag("openai")
                            Text("Anthropic Claude (Chính thức)").tag("anthropic")
                            Text("DeepSeek").tag("deepseek")
                            Text("Anthropic Claude (OpenRouter)").tag("openrouter")
                            Text("Groq Fast").tag("groq")
                            Text("Ollama Local (Offline)").tag("ollama")
                        }

                        if !existingProfiles.isEmpty {
                            Section("Nhân bản từ Profile đã lưu") {
                                ForEach(existingProfiles) { p in
                                    Text("📄 \(p.name)").tag("saved_\(p.id)")
                                }
                            }
                        }

                        Section("Tùy chỉnh") {
                            Text("Trống (Tự nhập từ đầu)").tag("custom")
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: selectedTemplateKey) { _, newKey in
                        applyTemplate(key: newKey)
                    }
                }

                Section(header: Text("Thông Tin Kết Nối")) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Tên Provider mới")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        TextField("VD: OpenRouter Cá Nhân, DeepSeek V3...", text: $name)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Định dạng API")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Picker("Định dạng API", selection: $apiFormat) {
                            Text("OpenAI").tag("openai")
                            Text("Anthropic").tag("anthropic")
                            Text("Gemini Web").tag("geminiWeb")
                            Text("AI Mode").tag("googleAIMode")
                            Text("ChatGPT Web").tag(ChatGPTWebClient.apiFormat)
                        }
                        // 5 định dạng không còn vừa một thanh phân đoạn trên iPhone (1.3.971) ⇒ menu xổ.
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .onChange(of: apiFormat) { _, newFormat in
                            // Chuyển sang Gemini Web / Chế độ AI từ mẫu trống: điền host để nút Lưu không bị khoá.
                            if newFormat == "geminiWeb", baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                baseURL = "https://gemini.google.com"
                            }
                            if newFormat == "googleAIMode", baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                baseURL = AIProviderProfile.defaultGoogleAIMode.baseURL
                            }
                            if newFormat == ChatGPTWebClient.apiFormat, baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                baseURL = AIProviderProfile.defaultChatGPTWeb.baseURL
                            }
                        }
                    }

                    if apiFormat == "geminiWeb" {
                        GeminiWebAccountRow()
                    } else if apiFormat == "googleAIMode" {
                        GoogleAIModeAccountRow()
                    } else if apiFormat == ChatGPTWebClient.apiFormat {
                        ChatGPTWebInfoRow()
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("API Base URL")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            TextField("https://...", text: $baseURL)
                                .font(.system(.body, design: .monospaced))
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("API Key")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            SecureField("Nhập API Key...", text: $apiKey)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        }
                    }
                }

                // Chế độ AI của Google (1.3.609) và ChatGPT Web (1.3.971) không có model để chọn — ẩn cả mục.
                if !hasFixedWebModel {
                    Section(header: Text("Model")) {
                        AIModelSectionRows(
                            list: $modelList,
                            providerName: name,
                            isLoadDisabled: baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                            load: { try await AIModelCatalogLoader.fetch(for: draftProfile) }
                        )
                    }
                }

                Section {
                    Button(action: saveNewProfile) {
                        HStack {
                            Spacer()
                            Text("Lưu Option Provider Mới")
                                .fontWeight(.bold)
                            Spacer()
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }.glassSheetRows() }
            .pageTitle("Thêm Option Provider Mới")
            .aiModelPickerHost()
        }
    }

    /// Định dạng đang chọn chạy bằng trang web, model cố định (Chế độ AI của Google, ChatGPT Web).
    private var hasFixedWebModel: Bool {
        apiFormat == "googleAIMode" || apiFormat == ChatGPTWebClient.apiFormat
    }

    private func applyTemplate(key: String) {
        if key.hasPrefix("saved_") {
            let savedId = String(key.dropFirst("saved_".count))
            if let p = existingProfiles.first(where: { $0.id == savedId }) {
                name = "\(p.name) (Bản sao)"
                baseURL = p.baseURL
                apiKey = p.apiKey
                apiFormat = p.apiFormat
                modelList = p.modelList
            }
        } else {
            switch key {
            case "gemini":
                name = "Google Gemini"
                baseURL = "https://generativelanguage.googleapis.com/v1beta/openai/"
                apiFormat = "openai"
                modelList = AIModelList()
            case "geminiWeb":
                name = "Google Gemini (Web)"
                baseURL = "https://gemini.google.com"
                apiFormat = "geminiWeb"
                modelList = AIModelList(models: GeminiWebClient.fallbackModelNames)
            case "googleAIMode":
                let template = AIProviderProfile.defaultGoogleAIMode
                name = template.name
                baseURL = template.baseURL
                apiFormat = template.apiFormat
                modelList = template.modelList
            case "chatgptWeb":
                let template = AIProviderProfile.defaultChatGPTWeb
                name = template.name
                baseURL = template.baseURL
                apiFormat = template.apiFormat
                modelList = template.modelList
            case "openai":
                name = "OpenAI"
                baseURL = "https://api.openai.com/v1"
                apiFormat = "openai"
                modelList = AIModelList()
            case "anthropic":
                name = "Anthropic Claude"
                baseURL = "https://api.anthropic.com/v1"
                apiFormat = "anthropic"
                modelList = AIModelList()
            case "deepseek":
                name = "DeepSeek"
                baseURL = "https://api.deepseek.com/v1"
                apiFormat = "openai"
                modelList = AIModelList()
            case "openrouter":
                name = "Anthropic Claude (OpenRouter)"
                baseURL = "https://openrouter.ai/api/v1"
                apiFormat = "openai"
                modelList = AIModelList()
            case "groq":
                name = "Groq Fast"
                baseURL = "https://api.groq.com/openai/v1"
                apiFormat = "openai"
                modelList = AIModelList()
            case "ollama":
                name = "Ollama Local (Offline)"
                baseURL = "http://localhost:11434/v1"
                apiFormat = "openai"
                modelList = AIModelList()
            default:
                name = ""
                baseURL = ""
                apiFormat = "openai"
                modelList = AIModelList()
            }
        }
    }

    /// Provider theo những gì đang nhập — để Load model trước khi lưu, và là bản sẽ lưu.
    private var draftProfile: AIProviderProfile {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        // Chế độ AI / ChatGPT Web không chọn model: luôn đúng một tên cố định, dù người dùng đổi định dạng từ mẫu khác.
        let list: AIModelList
        if apiFormat == "googleAIMode" {
            list = AIProviderProfile.defaultGoogleAIMode.modelList
        } else if apiFormat == ChatGPTWebClient.apiFormat {
            list = AIProviderProfile.defaultChatGPTWeb.modelList
        } else {
            list = modelList
        }
        var profile = AIProviderProfile(
            id: "custom_\(UUID().uuidString.prefix(8))",
            name: cleanName.isEmpty ? "Provider Tùy Chỉnh" : cleanName,
            baseURL: baseURL.trimmingCharacters(in: .whitespacesAndNewlines),
            apiKey: apiKey.trimmingCharacters(in: .whitespacesAndNewlines),
            temperature: 0.3,
            isCustom: true,
            authType: apiFormat == ChatGPTWebClient.apiFormat
                ? AIProviderProfile.defaultChatGPTWeb.authType
                : ((apiFormat == "geminiWeb" || apiFormat == "googleAIMode") ? "googleWebSession" : "apiKey"),
            apiFormat: apiFormat
        )
        profile.modelList = list
        return profile
    }

    private func saveNewProfile() {
        let profile = draftProfile
        // Không ghi sẵn model mẫu (tên cũ dần rồi gọi là lỗi) ⇒ phải có ít nhất một model thật mới lưu.
        guard !profile.availableModels.isEmpty else {
            ToastManager.shared.show(message: "Chưa có model nào. Bấm \"Load từ API\" hoặc thêm tên model.", type: .error)
            return
        }
        onAddProfile(profile)
        dismiss()
    }
}
