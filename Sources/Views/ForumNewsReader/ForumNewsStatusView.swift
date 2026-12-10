import SwiftUI

/// Trạng thái chờ / lỗi của màn đọc diễn đàn / tin tức: vòng xoay giữa màn; lỗi ⇒ lý do + link lỗi + "Thử lại" + "Mở
/// link lỗi" (khuôn `extensions-js.md` › "Mở link lỗi"; trình duyệt gắn ở màn qua `.errorLinkBrowser`).
struct ForumNewsStatusView: View {
    enum Status: Equatable {
        case loading
        case failed(message: String, link: SourceErrorLink?)
    }

    let state: Status
    let style: RichContentStyle
    @Binding var presentingLink: SourceErrorLink?
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            switch state {
            case .loading:
                ProgressView()
                    .tint(style.secondaryColor)
                Text("Đang tải…")
                    .font(.subheadline)
                    .foregroundColor(style.secondaryColor)
            case .failed(let message, let link):
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 32))
                    .foregroundColor(.orange)
                Text(message)
                    .font(.subheadline)
                    .foregroundColor(style.textColor)
                    .multilineTextAlignment(.center)
                    .lineLimit(6)
                ErrorLinkCaption(link: link)
                HStack(spacing: 10) {
                    Button("Thử lại", action: onRetry)
                        .buttonStyle(.appFilled)
                    ErrorLinkButton(link: link, presenting: $presentingLink, style: .bordered)
                }
            }
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
