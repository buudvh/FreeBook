import SwiftUI

/// Một nút của cụm nút dịch ở hàng aa…AA (`MeaningTranslateButtonRow`, mockup
/// https://claude.ai/artifact/24mDqWGaNdV3azNwJ2DYFX): icon 22 bo 5 giữa khung chạm 30 × 30, badge chữ nhỏ ở góc trên
/// phải phân biệt nút (anh Bửu: "Phân biệt bằng badge ở góc nút") — QT nền tối, Nhật / Anh nền vàng (icon riêng 名), EN nền
/// xám, VI nền trắng.
/// Đang chạy ⇒ viền màu nhấn quanh icon; không dùng được ⇒ mờ 35 %; đang chờ nút khác ⇒ khoá, không mờ.
struct MeaningTranslateButton: View {
    enum Icon {
        /// Icon app — QT.
        case app
        /// Ô 名 viền vàng — đoán phiên âm tên Nhật / Anh (kiểu B của mockup, anh Bửu chọn 2026-12-05).
        case phonetic
        case extensionIcon(localPath: String, iconUrl: String?)
    }

    struct Badge {
        let text: String
        let background: Color
        let foreground: Color

        private static let dark = Color(red: 0.11, green: 0.11, blue: 0.118)  // #1c1c1e

        static let quickTranslator = Badge(text: "QT", background: dark, foreground: .white)
        static func phonetic(_ text: String) -> Badge {
            Badge(text: text, background: Color(red: 1, green: 0.839, blue: 0.039), foreground: dark)  // #ffd60a
        }
        static func target(_ target: MeaningTranslateEngineSupport.Target) -> Badge {
            target == .english
                ? Badge(text: target.badgeText, background: Color(red: 0.282, green: 0.282, blue: 0.29), foreground: .white)  // #48484a
                : Badge(text: target.badgeText, background: Color(red: 0.949, green: 0.949, blue: 0.969), foreground: dark)  // #f2f2f7
        }
    }

    let icon: Icon
    let badge: Badge
    let accessibilityLabel: String
    var isRunning = false
    var isEnabled = true
    /// Nút khác đang chạy ⇒ không bấm được nhưng giữ nguyên dáng.
    var isLocked = false
    let action: () -> Void

    /// Icon app trong Assets (cùng ảnh với QT ở màn chọn bộ dịch — `TranslationEnginePickerSection`).
    private static let appIconAssetName = "LockScreenAppIcon"
    private static let iconSize: CGFloat = 22

    var body: some View {
        Button(action: action) {
            iconView
                .frame(width: Self.iconSize, height: Self.iconSize)
                .clipShape(RoundedRectangle(cornerRadius: 5))
                .overlay {
                    if isRunning {
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.accentColor, lineWidth: 2)
                            .padding(-1)
                    }
                }
                .frame(width: 30, height: 30)
                .overlay(alignment: .topTrailing) { badgeView }
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(!isEnabled || isLocked)
        .opacity(isEnabled ? 1 : 0.35)
        .accessibilityLabel(accessibilityLabel)
    }

    @ViewBuilder
    private var iconView: some View {
        switch icon {
        case .app:
            Image(Self.appIconAssetName)
                .resizable()
                .aspectRatio(contentMode: .fill)
        case .phonetic:
            // Chữ hạ sát đáy để badge góc trên phải không đè lên.
            Text(verbatim: "名")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .padding(.bottom, 1)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .background(Color(red: 0.227, green: 0.227, blue: 0.235))  // #3a3a3c
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(Color(red: 1, green: 0.839, blue: 0.039).opacity(0.75), lineWidth: 1)
                )
                .accessibilityHidden(true)
        case .extensionIcon(let localPath, let iconUrl):
            ExtensionIconView(localPath: localPath, iconUrl: iconUrl, size: Self.iconSize)
        }
    }

    private var badgeView: some View {
        Text(verbatim: badge.text)
            .font(.system(size: 8.5, weight: .heavy))
            .foregroundColor(badge.foreground)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 3)
            .frame(height: 11)
            .background(badge.background, in: RoundedRectangle(cornerRadius: 3.5))
            .overlay(RoundedRectangle(cornerRadius: 3.5).stroke(Color.black.opacity(0.3), lineWidth: 0.5))
            .accessibilityHidden(true)
    }
}
