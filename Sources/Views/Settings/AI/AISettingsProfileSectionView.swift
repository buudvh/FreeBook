import SwiftUI

/// Section hiển thị danh sách các Provider Profile đã lưu trong Cài đặt AI.
///
/// Từ 1.3.1262 (mockup https://claude.ai/artifact/XSnn6HKC2A2JaSqascuib6 khung 3) mỗi hàng có hai vùng chạm: vòng tròn đầu
/// hàng = chọn profile đang dùng (`onSelectProfile`); khối chữ + "›" = mở trang "Sửa profile" (`onEditProfile`). Theo
/// luật hàng danh sách: khối chữ dùng `.contentShape` + `.onTapGesture`, nút vòng tròn `.borderless`, không bọc cả hàng
/// trong `Button` (Form kích hoạt mọi nút trong hàng).
public struct AISettingsProfileSectionView: View {
    public let profiles: [AIProviderProfile]
    public let activeProfileId: String
    public let onSelectProfile: (String) -> Void
    public let onEditProfile: (String) -> Void
    public let onAddProfile: () -> Void

    public init(
        profiles: [AIProviderProfile],
        activeProfileId: String,
        onSelectProfile: @escaping (String) -> Void,
        onEditProfile: @escaping (String) -> Void,
        onAddProfile: @escaping () -> Void
    ) {
        self.profiles = profiles
        self.activeProfileId = activeProfileId
        self.onSelectProfile = onSelectProfile
        self.onEditProfile = onEditProfile
        self.onAddProfile = onAddProfile
    }

    public var body: some View {
        Section(header: Text("Profile (\(profiles.count))")) {
            if profiles.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle")
                            .foregroundColor(.blue)
                        Text("Chưa có cấu hình AI nào.")
                            .font(.subheadline)
                            .fontWeight(.medium)
                    }
                    Text("Bấm nút dấu cộng (+) ở góc trên bên phải để thêm cấu hình AI (Gemini, OpenAI, DeepSeek, Claude...).")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Button(action: onAddProfile) {
                        HStack {
                            Image(systemName: "plus.circle.fill")
                            Text("Thêm Cấu Hình Mới")
                        }
                        .font(.footnote.bold())
                    }
                    .padding(.top, 4)
                }
                .padding(.vertical, 6)
            } else {
                ForEach(profiles) { profile in
                    let isActive = profile.id == activeProfileId
                    HStack(alignment: .center, spacing: 10) {
                        Button { onSelectProfile(profile.id) } label: {
                            Image(systemName: isActive ? "largecircle.fill.circle" : "circle")
                                .font(.system(size: 20))
                                .foregroundColor(isActive ? .purple : .secondary)
                                .frame(width: 32, height: 36)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(isActive ? "\(profile.name), đang chọn" : "Chọn \(profile.name)")

                        HStack(alignment: .center, spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(profile.name)
                                        .font(.subheadline)
                                        .fontWeight(.semibold)
                                        .foregroundColor(.primary)
                                    if profile.isCustom {
                                        Text("Tự thêm")
                                            .font(.system(size: 9, weight: .bold))
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 2)
                                            .background(Color.blue.opacity(0.15))
                                            .foregroundColor(.blue)
                                            .cornerRadius(4)
                                    }
                                    if isActive {
                                        Text("Đang chọn")
                                            .font(.system(size: 9, weight: .bold))
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 2)
                                            .background(Color.purple.opacity(0.2))
                                            .foregroundColor(.purple)
                                            .cornerRadius(4)
                                    }
                                }
                                Text("\(profile.baseURL) • \(profile.selectedModel.isEmpty ? "Chưa có model" : profile.selectedModel)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundColor(.secondary)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { onEditProfile(profile.id) }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction(named: "Sửa") { onEditProfile(profile.id) }
                    }
                }
            }
        }
    }
}
