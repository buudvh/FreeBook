import SwiftUI

/// Màn khoá (mockup duyệt 2026-12-26). `isLocked == false` = chỉ che nội dung ở trình chuyển app, không có nút.
struct AppLockScreen: View {
    let controller: AppLockController

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 12) {
                Image(systemName: controller.isLocked ? "faceid" : "book.closed")
                    .font(.system(size: 52))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 104, height: 104)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 26))
                    .padding(.bottom, 12)
                    .accessibilityHidden(true)
                if controller.isLocked {
                    Text("Tàng Công Các đang khoá")
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)
                    Text("Dùng Face ID hoặc mật mã máy để mở")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Mở khoá") { controller.requestUnlock() }
                        .buttonStyle(.appFilled(.accentColor, fullWidth: false))
                        .padding(.top, 22)
                        .disabled(controller.isExitingNsfw)
                    if controller.isNsfwLocked {
                        Button("Thoát NSFW") { controller.exitNsfw() }
                            .frame(minHeight: 44)
                            .disabled(controller.isExitingNsfw)
                    }
                }
            }
            .padding(32)
        }
        .appAccentTint()
    }
}
