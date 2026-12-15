import SwiftUI

/// Một hàng của trang chi tiết playlist: bìa (vuông nhỏ cho nhạc, ngang 16:9 cho phim), dòng 1 tên bài / tập `.headline`,
/// dòng 2 nghệ sĩ / tên phim `.subheadline` màu phụ. Mục đang phát của playlist (`isCurrent`): tên màu nhấn + icon loa.
/// Thuần trình bày — chạm / xoá / đổi thứ tự do `List` của trang lo.
///
/// `rowSize` (1.3.1222): "Cỡ dòng" của kiểu Danh sách loại Video / Âm thanh (`BookListLayoutPreferences`) — bìa và chữ
/// phóng theo nấc như hàng Kệ; nấc mặc định giữ đúng cỡ cũ (bìa cao 52, font text style). Danh sách xổ dưới dải playlist
/// của màn xem phim (`VideoWatchPlaylistQueueList`) cũng truyền "Cỡ dòng" của loại Video từ 1.3.1223.
struct PlaylistItemRow: View {
    let item: PlaylistItem
    let kind: PlaylistKind
    /// Số thứ tự hiển thị (vị trí trong danh sách đang hiện, từ 1).
    let position: Int
    var isCurrent = false
    var rowSize: BookListRowSize = .default

    /// Cao bìa ở nấc mặc định (bìa nhạc vuông 52×52, bìa phim 92×52).
    private static let baseCoverHeight: CGFloat = 52

    /// Cao bìa ở một nấc — phóng theo tỉ lệ bề rộng bìa của nấc so với nấc mặc định (Kệ: 32…80 quanh 50) ⇒ cùng nhịp
    /// với hàng Kệ. Danh sách xổ của màn xem phim dùng để ước lượng chiều cao hàng.
    static func coverHeight(for rowSize: BookListRowSize) -> CGFloat {
        (baseCoverHeight * rowSize.coverWidth / BookListRowSize.default.coverWidth).rounded()
    }

    private var coverSize: CGSize {
        let height = Self.coverHeight(for: rowSize)
        switch kind {
        case .audio: return CGSize(width: height, height: height)
        case .video: return CGSize(width: (height * 16 / 9).rounded(), height: height)
        }
    }

    var body: some View {
        let cover = coverSize
        HStack(spacing: 12) {
            Text("\(position)")
                .font(rowSize.font(.subheadline, base: 15).monospacedDigit())
                .foregroundColor(.secondary)
                .frame(minWidth: 22, alignment: .trailing)
            RemoteCoverImage(url: item.coverUrl, referer: item.coverReferer, placeholderSymbol: kind.symbolName)
                .frame(width: cover.width, height: cover.height)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayTitle(kind: kind))
                    .font(rowSize.font(.headline, base: 17, weight: .semibold))
                    .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    .lineLimit(rowSize.titleLineLimit)
                if !item.subtitle.isEmpty {
                    Text(item.displaySubtitle(kind: kind))
                        .font(rowSize.font(.subheadline, base: 15))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if isCurrent {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.tint)
                    .accessibilityLabel("Đang phát")
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
