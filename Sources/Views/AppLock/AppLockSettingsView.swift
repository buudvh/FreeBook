import SwiftUI

/// Cài đặt › Chung › Khoá app (mockup duyệt 2026-12-26). Bật hay tắt khoá đều phải xác thực trước.
struct AppLockSettingsView: View {
    @AppStorage(AppLockSettings.locksAppKey) private var locksApp = false
    @AppStorage(AppLockSettings.locksNsfwKey) private var locksNsfw = false
    @AppStorage(AppLockSettings.keepsNsfwKey) private var keepsNsfw = false
    @AppStorage(AppLockSettings.relockDelayKey) private var relockDelay = AppLockSettings.defaultRelockDelay
    @State private var coversSwitcher = AppLockSettings.coversSwitcher

    var body: some View {
        Form { Group {
            Section(header: Text("Khoá bằng Face ID")) {
                Toggle(isOn: protected($locksApp)) {
                    toggleLabel("Khoá cả app", detail: "Hỏi mỗi khi mở app", symbol: "lock")
                }
                Toggle(isOn: protected($locksNsfw)) {
                    toggleLabel("Khoá nội dung nhạy cảm", detail: "Hỏi khi bật công tắc NSFW", symbol: "eye.slash")
                }
                Toggle(isOn: $keepsNsfw) {
                    toggleLabel("Giữ NSFW khi rời app", detail: "Che màn, mở khoá để xem tiếp", symbol: "eye")
                }
                .disabled(!locksNsfw)
            }

            Section(header: Text("Khoá lại sau khi rời app")) {
                ForEach(AppLockSettings.relockDelays, id: \.self) { seconds in
                    Button {
                        relockDelay = seconds
                    } label: {
                        HStack {
                            Text(AppLockSettings.title(ofDelay: seconds))
                                .foregroundStyle(.primary)
                            Spacer()
                            if relockDelay == seconds {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(relockDelay == seconds ? .isSelected : [])
                }
            }
            .disabled(!locksApp)

            Section {
                Toggle(isOn: coverBinding) {
                    toggleLabel("Che màn khi chuyển app", detail: "Ảnh thu nhỏ của app không lộ nội dung", symbol: "rectangle.on.rectangle")
                }
            } header: {
                SectionHelpHeader("Riêng tư", paragraphs: [
                    "Face ID không nhận được thì dùng mật mã của máy.",
                    "Giữ NSFW khi rời app: đang bật NSFW thì rời app là khoá ngay và luôn che màn. Tắt thì rời app là tự thoát NSFW.",
                    "TTS, nhạc và tải truyện vẫn chạy khi app đang khoá. Màn khoá của máy vẫn hiện tên truyện đang nghe."
                ])
            }
        }.glassSheetRows() }
        .backPageTitle("Khoá app")
        .onChange(of: locksApp) { _, _ in coversSwitcher = AppLockSettings.coversSwitcher }
    }

    private var coverBinding: Binding<Bool> {
        Binding(
            get: { coversSwitcher },
            set: { isOn in
                coversSwitcher = isOn
                UserDefaults.standard.set(isOn, forKey: AppLockSettings.coversSwitcherKey)
            }
        )
    }

    /// Chỉ ghi công tắc khi xác thực xong; huỷ thì công tắc đứng yên.
    private func protected(_ source: Binding<Bool>) -> Binding<Bool> {
        Binding(
            get: { source.wrappedValue },
            set: { isOn in
                Task { @MainActor in
                    let reason = isOn ? "Bật khoá" : "Tắt khoá"
                    switch await AppLockAuthenticator.shared.authenticate(reason: reason) {
                    case .success:
                        source.wrappedValue = isOn
                    case .denied:
                        break
                    case .unavailable:
                        // Không có mật mã máy: tắt được, bật thì vô nghĩa.
                        if isOn {
                            ToastManager.shared.show(message: "Máy chưa đặt mật mã nên chưa khoá được", type: .error, recordsInInbox: false)
                        } else {
                            source.wrappedValue = false
                        }
                    }
                }
            }
        )
    }

    private func toggleLabel(_ title: String, detail: String, symbol: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: symbol)
        }
    }
}
