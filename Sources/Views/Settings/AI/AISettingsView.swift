import SwiftUI

/// Màn hình Cài đặt API AI & Quản lý danh sách Provider Profiles. Gọn lại ở 1.3.1262 (anh Bửu duyệt mockup
/// https://claude.ai/artifact/XSnn6HKC2A2JaSqascuib6 khung 3): danh sách profile + nhóm "Khác"; chi tiết và tham số của
/// profile nằm ở trang "Sửa profile" (`+ProfileEditor`).
public struct AISettingsView: View {
    @Environment(\.dismiss) internal var dismiss

    @State internal var config: AIConfiguration = AISettingsStore.shared.loadConfiguration()
    @State internal var modelsText: String = ""
    @State internal var apiKeysText: String = ""
    @State internal var isTestingConnection = false
    @State internal var testResultMessage: String? = nil
    @State internal var isTestSuccess = false
    @State internal var isFetchingModels = false
    @State internal var showingAddProviderSheet = false
    /// Số tài khoản Google của provider Chế độ AI (1.3.616) — đọc Keychain nên giữ ở `@State`, làm mới khi cần.
    @State internal var googleAccountCount: Int = 0
    /// Trang "Sửa profile" (`profileEditorPage`) đang mở — đẩy bằng `navigationDestination(isPresented:)`.
    @State internal var showingProfileEditor = false
    /// `true` khi mở dạng sheet (Trợ lý AI): hiện tiêu đề trang; đẩy từ Cài đặt thì có nút back, không hiện.
    let isPresentedAsSheet: Bool

    public init(isPresentedAsSheet: Bool = false) {
        self.isPresentedAsSheet = isPresentedAsSheet
    }

    public var body: some View {
        Form { Group {
            // Danh sách profile: vòng tròn = chọn profile đang dùng, phần còn lại của hàng = chọn rồi mở "Sửa profile"
            // (`profileEditorPage` ở `+ProfileEditor`, 1.3.1262 — trước là hai nhóm chi tiết + tham số giữa màn này).
            AISettingsProfileSectionView(
                profiles: config.profiles,
                activeProfileId: config.activeProfileId,
                onSelectProfile: { selectProfile($0) },
                onEditProfile: { id in
                    selectProfile(id)
                    showingProfileEditor = true
                },
                onAddProfile: { showingAddProviderSheet = true }
            )

            // Ba lối vào lẻ (mỗi cái từng là một nhóm riêng) gộp một nhóm. Nút "Dọn dẹp tất cả phiên chat" đã bỏ —
            // màn Lịch sử chat có sẵn nút đó.
            Section(header: Text("Khác")) {
                // Tài khoản Google (1.3.614) — mỗi profile Chế độ AI là một tài khoản, xoay vòng khi bị giới hạn.
                NavigationLink {
                    GoogleAccountsView()
                } label: {
                    LabeledContent {
                        Text("\(googleAccountCount)")
                    } label: {
                        Label {
                            Text("Tài khoản Google")
                        } icon: {
                            Image(systemName: "person.2.circle")
                                .foregroundColor(.green)
                        }
                    }
                }

                NavigationLink {
                    AIPromptSettingsView()
                } label: {
                    Label {
                        Text("Tùy chỉnh Prompt AI & Trích xuất")
                    } icon: {
                        Image(systemName: "text.bubble.fill")
                            .foregroundColor(.purple)
                    }
                }

                NavigationLink {
                    AIChatAllSessionsManagerView()
                } label: {
                    Label {
                        Text("Lịch sử chat")
                    } icon: {
                        Image(systemName: "bubble.left.and.bubble.right.fill")
                            .foregroundColor(.blue)
                    }
                }
            }
        }.glassSheetRows() }
        .pageTitle("Cấu hình AI", style: isPresentedAsSheet ? .leading : .centered)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: { showingAddProviderSheet = true }) {
                    Image(systemName: "plus")
                        .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                        .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                        .contentShape(Rectangle())
                }
            }
        }
        .sheet(isPresented: $showingAddProviderSheet) {
            Group {
                AddProviderProfileSheet(existingProfiles: config.profiles) { newProfile in
                    config.updateActiveProfile(newProfile)
                    config.activeProfileId = newProfile.id
                    modelsText = newProfile.availableModels.joined(separator: "\n")
                    apiKeysText = newProfile.allEffectiveApiKeys().joined(separator: "\n")
                    saveConfigSilently()
                }
                .presentationDragIndicator(.visible)
            }
            .appGlassSheet()
        }
        .navigationDestination(isPresented: $showingProfileEditor) { profileEditorPage }
        .onAppear {
            config = AISettingsStore.shared.loadConfiguration()
            modelsText = config.activeProfile.availableModels.joined(separator: "\n")
            apiKeysText = config.activeProfile.allEffectiveApiKeys().joined(separator: "\n")
            refreshGoogleAccountCount()
        }
        .task {
            // Nâng cấp: gắn phiên Google đang có thành tài khoản của provider Chế độ AI (một lần, có cờ).
            await GoogleSessionSwitcher.shared.migrateIfNeeded(profile: config.activeProfile)
            refreshGoogleAccountCount()
        }
        .onChange(of: config) { _, newConfig in
            AISettingsStore.shared.saveConfiguration(newConfig)
        }
        .onChange(of: modelsText) { _, newText in
            syncModelsFromText(newText)
            AISettingsStore.shared.saveConfiguration(config)
        }
        .onChange(of: apiKeysText) { _, newText in
            syncApiKeysFromText(newText)
            AISettingsStore.shared.saveConfiguration(config)
        }
        .onDisappear {
            saveConfigSilently()
        }
        .onReceive(NotificationCenter.default.publisher(for: AISettingsStore.didChangeNotification)) { _ in
            let latest = AISettingsStore.shared.loadConfiguration()
            if latest != config {
                config = latest
                modelsText = config.activeProfile.availableModels.joined(separator: "\n")
                apiKeysText = config.activeProfile.allEffectiveApiKeys().joined(separator: "\n")
            }
            refreshGoogleAccountCount()
        }
    }

    internal var parsedKeysCount: Int {
        apiKeysText.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .count
    }

    internal var parsedModelsCount: Int {
        modelsText.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .count
    }
}
