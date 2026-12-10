import SwiftUI

/// Thẻ nội dung nhúng của site quen (mockup F3: "Xem trước YouTube · chạm để phát"): ảnh xem trước (YouTube) hoặc ô tối +
/// tên site. Có khung phát (`playerURL`) ⇒ chạm thay thẻ bằng `RichEmbedPlayerView` 16:9 tại chỗ; không có ⇒ mở trang gốc.
struct RichEmbedCard: View {
    let embed: RichBlock.Embed
    let style: RichContentStyle
    let onOpenURL: (String) -> Void

    @State private var isPlaying = false

    var body: some View {
        if isPlaying, !embed.playerURL.isEmpty {
            RichEmbedPlayerView(url: embed.playerURL)
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            Button {
                if embed.playerURL.isEmpty {
                    onOpenURL(embed.pageURL)
                } else {
                    isPlaying = true
                }
            } label: {
                preview
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button {
                    onOpenURL(embed.pageURL)
                } label: {
                    Label("Mở trang \(embed.site)", systemImage: "safari")
                }
            }
        }
    }

    private var preview: some View {
        Color.black
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .overlay {
                if let thumbnail = embed.thumbnail {
                    RichRemoteImage(url: thumbnail, headers: [:], placeholderHeight: 1, cornerRadius: 0)
                }
            }
            .overlay {
                Image(systemName: embed.playerURL.isEmpty ? "safari" : "play.circle.fill")
                    .font(.system(size: 44))
                    .foregroundColor(.white.opacity(0.9))
            }
            .overlay(alignment: .bottomLeading) {
                Text(embed.playerURL.isEmpty ? "\(embed.site) · chạm để mở" : "Xem trước \(embed.site) · chạm để phát")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.black.opacity(0.55), in: Capsule())
                    .padding(8)
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
