import SwiftUI

/// Trang "Sửa profile" của màn Cấu hình AI (1.3.1262, anh Bửu duyệt mockup https://claude.ai/artifact/XSnn6HKC2A2JaSqascuib6
/// khung 3): các hàng của hai nhóm "Chi tiết profile" + "Tham số AI & kiểm tra" cũ, dời nguyên sang trang đẩy từ hàng
/// profile (`AISettingsProfileSectionView.onEditProfile`), chia lại nhóm: Profile · API keys · Model · Tham số & kiểm tra ·
/// Xoá. Mọi hàng vẫn sửa **profile đang dùng** (`config.activeProfile`, `updateActiveProfile` đặt luôn profile đó làm đang
/// dùng) — mở trang của một profile là chọn nó trước, như màn cũ chỉ hiện chi tiết của profile đang chọn.
///
/// Là một `some View` của chính `AISettingsView` (đẩy bằng `navigationDestination(isPresented:)`) để dùng chung state
/// (`config`, `apiKeysText`, kết quả kiểm tra…) và các hàm ở `+Actions` / `+Models`, không chép logic.
extension AISettingsView {
    internal var profileEditorPage: some View {
        Form { Group {
            profileSection
            if !isWebProfile {
                apiKeysSection
            }
            // Chế độ AI của Google (1.3.609) và ChatGPT Web (1.3.971) không có model để chọn — ẩn cả khối.
            if !config.activeProfile.hasFixedWebModel {
                Section(header: Text("Model")) {
                    modelManagementRows
                }
            }
            parametersSection
            Section {
                Button(role: .destructive) {
                    deleteCurrentProfile()
                    showingProfileEditor = false
                } label: {
                    HStack {
                        Spacer()
                        Image(systemName: "trash")
                        Text("Xoá profile này")
                        Spacer()
                    }
                }
            }
        }.glassSheetRows() }
        .backPageTitle("Sửa profile")
        .aiModelPickerHost()
    }

    /// Gemini Web, Chế độ AI của Google, ChatGPT Web: đăng nhập web thay cho URL + key.
    private var isWebProfile: Bool {
        config.activeProfile.isGeminiWeb || config.activeProfile.isGoogleAIMode || config.activeProfile.isChatGPTWeb
    }

    @ViewBuilder
    private var profileSection: some View {
        Section(header: Text("Profile")) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Tên profile")
                    .font(.caption)
                    .foregroundColor(.secondary)
                TextField("Tên Provider...", text: Binding(
                    get: { config.activeProfile.name },
                    set: { newName in
                        var p = config.activeProfile
                        p.name = newName
                        config.updateActiveProfile(p)
                    }
                ))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Định dạng API")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Picker("Định dạng API", selection: Binding(
                    get: { config.activeProfile.apiFormat },
                    set: { newFormat in
                        var p = config.activeProfile
                        p.apiFormat = newFormat
                        // Chuyển sang Chế độ AI từ profile trống: điền host để nút kiểm tra kết nối không bị khoá.
                        if newFormat == "googleAIMode", p.baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            p.baseURL = AIProviderProfile.defaultGoogleAIMode.baseURL
                        }
                        if newFormat == ChatGPTWebClient.apiFormat, p.baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            p.baseURL = AIProviderProfile.defaultChatGPTWeb.baseURL
                        }
                        config.updateActiveProfile(p)
                    }
                )) {
                    Text("OpenAI").tag("openai")
                    Text("Anthropic").tag("anthropic")
                    Text("Gemini Web").tag("geminiWeb")
                    Text("AI Mode").tag("googleAIMode")
                    Text("ChatGPT Web").tag(ChatGPTWebClient.apiFormat)
                }
                // 5 định dạng không còn vừa một thanh phân đoạn trên iPhone (1.3.971) ⇒ menu xổ.
                .pickerStyle(.menu)
                .labelsHidden()
            }

            if config.activeProfile.isGeminiWeb {
                GeminiWebAccountRow()
            } else if config.activeProfile.isGoogleAIMode {
                GoogleAIModeAccountRow(profile: config.activeProfile)
            } else if config.activeProfile.isChatGPTWeb {
                ChatGPTWebInfoRow()
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("API Base URL")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    TextField("https://...", text: Binding(
                        get: { config.activeProfile.baseURL },
                        set: { newURL in
                            var p = config.activeProfile
                            p.baseURL = newURL
                            config.updateActiveProfile(p)
                        }
                    ))
                    .font(.system(.body, design: .monospaced))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                }
            }

            if config.activeProfile.apiFormat == "anthropic" {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Định dạng Header Auth (Anthropic)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Picker("Header Auth", selection: Binding(
                        get: { config.activeProfile.anthropicAuthHeader },
                        set: { newHeader in
                            var p = config.activeProfile
                            p.anthropicAuthHeader = newHeader
                            config.updateActiveProfile(p)
                        }
                    )) {
                        Text("Authorization: Bearer <token>").tag("bearer")
                        Text("x-api-key").tag("x-api-key")
                    }
                    .pickerStyle(.segmented)
                }
            }
        }
    }

    private var apiKeysSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Spacer()
                    clipboardToolbar(for: $apiKeysText) {
                        syncApiKeysFromText(apiKeysText)
                    }
                }
                TextEditor(text: $apiKeysText)
                    .font(.system(.caption, design: .monospaced))
                    .frame(minHeight: 70)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                    )
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onChange(of: apiKeysText) { _, newText in
                        syncApiKeysFromText(newText)
                    }
            }
        } header: {
            SectionHelpHeader("API keys (\(parsedKeysCount))", paragraphs: [
                "Mỗi dòng 1 key. Tự động chuyển key tiếp theo khi gặp lỗi quota hoặc 401/403/429."
            ])
        }
    }

    private var parametersSection: some View {
        Section(header: Text("Tham số & kiểm tra")) {
            // Gemini Web, Chế độ AI của Google và ChatGPT Web không nhận temperature — ẩn để khỏi gợi ý một tham số vô hiệu.
            if !config.activeProfile.isGeminiWeb && !config.activeProfile.hasFixedWebModel {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Temperature (Độ sáng tạo)")
                        Spacer()
                        Text(String(format: "%.1f", config.activeProfile.temperature))
                            .foregroundColor(.secondary)
                    }
                    Slider(
                        value: Binding(
                            get: { config.activeProfile.temperature },
                            set: { newTemp in
                                var p = config.activeProfile
                                p.temperature = newTemp
                                config.updateActiveProfile(p)
                            }
                        ),
                        in: 0.0...1.0,
                        step: 0.1
                    )
                }
            }

            Button(action: testConnection) {
                HStack {
                    Spacer()
                    if isTestingConnection {
                        ProgressView()
                            .padding(.trailing, 6)
                    } else {
                        Image(systemName: "bolt.horizontal.fill")
                            .padding(.trailing, 2)
                    }
                    Text("Kiểm tra kết nối API")
                        .fontWeight(.medium)
                    Spacer()
                }
            }
            .disabled(isTestingConnection || config.activeProfile.baseURL.isEmpty)

            if let message = testResultMessage {
                HStack(spacing: 8) {
                    Image(systemName: isTestSuccess ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundColor(isTestSuccess ? .green : .red)
                    Text(message)
                        .font(.footnote)
                        .foregroundColor(isTestSuccess ? .green : .red)
                }
                // Lỗi cần mở trang của provider web (captcha Chế độ AI 1.3.609, ChatGPT Web 1.3.971): mở trong trình duyệt bypass.
                if !isTestSuccess, AIWebRecoveryButtons.applies(to: message) {
                    AIWebRecoveryButtons(text: message)
                }
            }
        }
    }
}
