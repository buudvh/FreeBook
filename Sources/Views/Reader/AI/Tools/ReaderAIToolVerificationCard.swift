import SwiftUI

/// Trang web đòi captcha / đăng nhập: người đọc tự mở trang rồi tìm lại. App không vượt captcha.
struct ReaderAIToolVerificationCard: View {
    let verification: AIExtensionToolOutput.Verification
    let onRetry: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verification.title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.orange)
            if !verification.text.isEmpty {
                Text(verification.text)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            HStack(spacing: 8) {
                Button(verification.button) { AIToolVerificationLauncher.shared.open(verification) }
                    .buttonStyle(.appFilled(.orange))
                Button("Tìm lại") { onRetry?() }
                    .buttonStyle(.appFilled(Color(uiColor: .systemGray3)))
                    .disabled(onRetry == nil)
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.orange.opacity(0.5), lineWidth: 1))
    }
}
