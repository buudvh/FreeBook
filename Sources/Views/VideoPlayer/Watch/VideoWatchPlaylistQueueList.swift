import SwiftUI

/// Danh sách xổ dưới dải playlist của màn xem (`VideoWatchPlaylistBar`): các mục của playlist phim theo **thứ tự người dùng
/// xếp** (không theo thứ tự xáo — như trang Danh sách của màn nghe), lấy bản mới nhất của playlist (mục thêm / bớt giữa
/// chừng hiện ngay, NSFW ẩn theo công tắc chung); playlist đã bị xoá ⇒ bản chụp của hàng đợi.
///
/// Bố cục theo **Kiểu hiển thị của loại Video** (`BookListLayoutPreferences`, cùng cài đặt với Kệ khi chọn chip Video và
/// trang chi tiết playlist phim — 1.3.1223; màn xem không có nút đổi kiểu):
/// - Danh sách: hàng `PlaylistItemRow` bìa ngang 16:9 theo "Cỡ dòng", vạch mảnh giữa các hàng.
/// - Lưới / Chỉ bìa: thẻ `PlaylistItemGridCard` bìa 16:9, số cột theo cài đặt.
///
/// Màn xem ép nền tối nên chữ trắng; mục đang phát tô màu nhấn theo **id mục**. Nội dung (ước lượng) cao quá `maxHeight`
/// ⇒ khung cao `maxHeight` cuộn bên trong, xổ ra / đổi mục thì cuộn tới mục đang phát; thấp hơn ⇒ hiện hết.
/// Chạm ⇒ `PlaylistPlaybackCoordinator.jumpVideo(to:)`.
struct VideoWatchPlaylistQueueList: View {
    let queue: PlaylistPlaybackQueue

    @AppStorage(RepositoryFilterPolicy.includeNsfwDefaultsKey) private var includeNsfw = false
    /// Bề ngang khung (đo) — lưới cần để ước lượng chiều cao; 0 = chưa đo.
    @State private var boxWidth: CGFloat = 0

    /// Cao tối đa trước khi cuộn bên trong (≈ 4,5 hàng Danh sách ở cỡ mặc định 68 pt — hàng dưới lộ một nửa).
    private static let maxHeight: CGFloat = 310
    /// Lề ngang của dải playlist trên màn xem (16 × 2) — trừ khỏi bề ngang màn khi chưa đo được khung.
    private static let screenMargins: CGFloat = 32
    private static let gridPadding: CGFloat = 8
    private static let gridColumnSpacing: CGFloat = 8
    /// Phần dưới bìa của thẻ Lưới: cách 6 + tên 2 dòng 13 pt (~32) + cách 3 + dòng phụ `.caption2` (~13).
    private static let gridCaptionHeight: CGFloat = 54
    private static let separatorHeight: CGFloat = 0.5
    private static let rowVerticalPadding: CGFloat = 8

    private var items: [PlaylistItem] {
        guard let playlist = PlaylistRepository.shared.playlist(id: queue.playlistId) else { return queue.items }
        return PlaylistRepository.visibleItems(of: playlist, includeNsfw: includeNsfw, onlyNsfw: queue.onlyNsfw)
    }

    var body: some View {
        let rows = items
        let current = queue.currentItemId
        let layout = BookListLayoutPreferences.shared.layout(for: .video)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        Group {
            if estimatedHeight(count: rows.count, layout: layout) <= Self.maxHeight {
                content(rows, current: current, layout: layout)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        content(rows, current: current, layout: layout)
                    }
                    .frame(height: Self.maxHeight)
                    .onAppear { scroll(proxy, to: current, animated: false) }
                    .onChange(of: current) { _, newValue in scroll(proxy, to: newValue, animated: true) }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.07), in: shape)
        .clipShape(shape)
        .background(widthReader)
    }

    @ViewBuilder
    private func content(_ rows: [PlaylistItem], current: UUID?, layout: BookListLayout) -> some View {
        if layout.mode.isGrid {
            grid(rows, current: current, mode: layout.mode, columns: layout.columns)
        } else {
            rowStack(rows, current: current, rowSize: layout.rowSize)
        }
    }

    private func rowStack(_ rows: [PlaylistItem], current: UUID?, rowSize: BookListRowSize) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { position, item in
                VStack(spacing: 0) {
                    if position > 0 {
                        Rectangle()
                            .fill(Color.white.opacity(0.08))
                            .frame(height: Self.separatorHeight)
                    }
                    Button {
                        select(item, position: position)
                    } label: {
                        PlaylistItemRow(
                            item: item,
                            kind: .video,
                            position: position + 1,
                            isCurrent: item.id == current,
                            rowSize: rowSize
                        )
                        .padding(.vertical, Self.rowVerticalPadding)
                        .padding(.leading, 8)
                        .padding(.trailing, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Phát mục này")
                }
                .id(item.id)
            }
        }
    }

    private func grid(_ rows: [PlaylistItem], current: UUID?, mode: BookListLayoutMode, columns: Int) -> some View {
        let gridColumns = Array(
            repeating: GridItem(.flexible(), spacing: Self.gridColumnSpacing, alignment: .top),
            count: columns
        )
        return LazyVGrid(columns: gridColumns, alignment: .leading, spacing: Self.gridRowSpacing(mode)) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { position, item in
                Button {
                    select(item, position: position)
                } label: {
                    PlaylistItemGridCard(
                        item: item,
                        kind: .video,
                        position: position + 1,
                        mode: mode,
                        aspectRatio: BookListLayoutScope.video.coverAspectRatio,
                        isCurrent: item.id == current
                    )
                }
                .buttonStyle(.plain)
                .accessibilityHint("Phát mục này")
                .id(item.id)
            }
        }
        .padding(Self.gridPadding)
    }

    private func select(_ item: PlaylistItem, position: Int) {
        AppLogger.shared.log("🎶 [VideoWatch] Chọn mục \(position + 1) của playlist «\(queue.name)»")
        PlaylistPlaybackCoordinator.shared.jumpVideo(to: item.id)
    }

    // MARK: - Ước lượng chiều cao (chọn hiện hết hay khung cuộn, không đo nội dung ⇒ không giật lúc xổ)

    private static func gridRowSpacing(_ mode: BookListLayoutMode) -> CGFloat {
        mode == .coverOnly ? 8 : 12
    }

    private func estimatedHeight(count: Int, layout: BookListLayout) -> CGFloat {
        guard count > 0 else { return 0 }
        if layout.mode.isGrid {
            let columns = max(layout.columns, 1)
            let width = boxWidth > 0 ? boxWidth : fallbackWidth
            let spacing = Self.gridColumnSpacing * CGFloat(columns - 1)
            let cardWidth = max((width - Self.gridPadding * 2 - spacing) / CGFloat(columns), 1)
            let coverHeight = cardWidth / BookListLayoutScope.video.coverAspectRatio
            let cardHeight = coverHeight + (layout.mode == .grid ? Self.gridCaptionHeight : 0)
            let rowCount = (count + columns - 1) / columns
            return Self.gridPadding * 2
                + cardHeight * CGFloat(rowCount)
                + Self.gridRowSpacing(layout.mode) * CGFloat(rowCount - 1)
        }
        let rowHeight = Self.listRowHeight(layout.rowSize)
        return rowHeight * CGFloat(count) + Self.separatorHeight * CGFloat(count - 1)
    }

    /// Cao một hàng Danh sách: bìa hoặc khối chữ (tên 1 dòng ~1,3 × cỡ chữ + cách 2 + dòng phụ ~1,33 × cỡ chữ — nấc mặc
    /// định 22 + 2 + 20 = 44 < bìa 52), cộng đệm trên dưới.
    private static func listRowHeight(_ rowSize: BookListRowSize) -> CGFloat {
        let cover = PlaylistItemRow.coverHeight(for: rowSize)
        let text = (17 * rowSize.scale * 1.3 + 2 + 15 * rowSize.scale * 1.33).rounded(.up)
        return max(cover, text) + rowVerticalPadding * 2
    }

    /// Bề ngang dùng khi chưa đo được (khung đầu tiên): bề ngang màn của cửa sổ trừ lề — máy rộng không bị lật từ "hiện
    /// hết" sang khung cuộn sau khi đo.
    private var fallbackWidth: CGFloat {
        let screenWidth = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.screen.bounds.width }
            .first ?? 375
        return screenWidth - Self.screenMargins
    }

    private var widthReader: some View {
        GeometryReader { geometry in
            Color.clear
                .onAppear { boxWidth = geometry.size.width }
                .onChange(of: geometry.size.width) { _, newValue in boxWidth = newValue }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, to id: UUID?, animated: Bool) {
        guard let id else { return }
        if animated {
            withAnimation(.easeInOut(duration: 0.3)) {
                proxy.scrollTo(id, anchor: .center)
            }
        } else {
            proxy.scrollTo(id, anchor: .center)
        }
    }
}
