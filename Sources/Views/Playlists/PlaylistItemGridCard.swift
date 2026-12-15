import SwiftUI

/// Thẻ một mục trong lưới của trang chi tiết playlist (1.3.1222) và danh sách xổ dưới dải playlist của màn xem phim
/// (`VideoWatchPlaylistQueueList`, 1.3.1223) — khi Kiểu hiển thị của loại Video / Âm thanh là Lưới hoặc Chỉ bìa
/// (`BookListLayoutPreferences`, cùng cài đặt với Kệ khi chọn chip loại đó):
/// - `.grid`: bìa; dưới bìa là tên bài / tập 2 dòng + dòng "số thứ tự · nghệ sĩ / tên phim".
/// - `.coverOnly`: tên + nghệ sĩ / tên phim trên dải tối ở đáy bìa (`CoverCaptionStrip`, như thẻ Kệ).
///
/// Bìa `RemoteCoverImage` (mục playlist không phải `Book`, không ghi `covers/`) trong khung màu tỉ lệ cố định
/// (`BookListLayoutScope.coverAspectRatio`: phim 16:9, nhạc 1:1) — bề rộng do cột lưới quyết định. Mục đang phát: viền màu
/// nhấn quanh bìa + vòng loa góc trên phải, tên màu nhấn (kiểu Lưới). Thuần trình bày — chạm / nhấn giữ do trang lo.
struct PlaylistItemGridCard: View {
    let item: PlaylistItem
    let kind: PlaylistKind
    /// Số thứ tự hiển thị (vị trí trong danh sách đang hiện, từ 1).
    let position: Int
    let mode: BookListLayoutMode
    /// Rộng : cao của bìa.
    let aspectRatio: CGFloat
    var isCurrent = false

    private static let cornerRadius: CGFloat = 8

    var body: some View {
        let title = item.displayTitle(kind: kind)
        VStack(alignment: .leading, spacing: 6) {
            cover(title: title)

            if mode == .grid {
                VStack(alignment: .leading, spacing: 3) {
                    // Giữ chỗ đủ 2 dòng: thẻ cùng hàng có dòng phụ thẳng hàng dù tên dài ngắn khác nhau.
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                        .lineLimit(2, reservesSpace: true)
                        .multilineTextAlignment(.leading)
                    Text(item.subtitle.isEmpty ? "\(position)" : "\(position) · \(item.displaySubtitle(kind: kind))")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(isCurrent ? "Đang phát" : "")
    }

    private func cover(title: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
        return Color(.secondarySystemBackground)
            .aspectRatio(aspectRatio, contentMode: .fit)
            .overlay {
                RemoteCoverImage(url: item.coverUrl, referer: item.coverReferer, placeholderSymbol: kind.symbolName)
            }
            .overlay(alignment: .bottom) {
                if mode == .coverOnly {
                    caption(title: title)
                }
            }
            .overlay(alignment: .topTrailing) {
                if isCurrent {
                    nowPlayingBadge
                }
            }
            .clipShape(shape)
            .overlay {
                if isCurrent {
                    shape.strokeBorder(Color.accentColor, lineWidth: 2)
                }
            }
    }

    private func caption(title: String) -> some View {
        // Bìa ngang 16:9 thấp: một dòng tên và phần chuyển thấp, không thì dải chữ che gần hết bìa (như thẻ Kệ).
        let isLandscape = aspectRatio > 1
        return CoverCaptionStrip(
            title: title,
            subtitle: item.displaySubtitle(kind: kind),
            titleLineLimit: isLandscape ? 1 : 2,
            fadeHeight: isLandscape ? CoverCaptionStrip.compactFadeHeight : CoverCaptionStrip.regularFadeHeight
        )
    }

    /// Vòng tối + loa màu nhấn (không tô nền đặc màu nhấn — luật `WHITE_TINT_FILL`).
    private var nowPlayingBadge: some View {
        Image(systemName: "speaker.wave.2.fill")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.tint)
            .frame(width: 24, height: 24)
            .background(Color.black.opacity(0.6), in: Circle())
            .padding(5)
    }
}
