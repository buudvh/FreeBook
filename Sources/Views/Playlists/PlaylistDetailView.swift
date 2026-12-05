import SwiftUI

/// Trang chi tiết một playlist (trang đẩy vào từ thẻ ở tab Playlist): đầu trang (`PlaylistDetailHeader`) rồi danh sách mục
/// theo thứ tự người dùng xếp.
///
/// - **Kiểu hiển thị** (1.3.1222) theo cài đặt của loại: playlist video ⇒ scope Video, playlist nhạc ⇒ scope Âm thanh
///   (`BookListLayoutPreferences`, cùng chỗ với Kệ khi chọn chip loại đó; đọc trong `body` nên chỉnh ở sheet là vẽ lại
///   ngay). Danh sách: hàng `PlaylistItemRow` theo "Cỡ dòng". Lưới / Chỉ bìa: `ScrollView` + `LazyVGrid` thẻ
///   `PlaylistItemGridCard` theo số cột. "Sắp xếp lại" cần `List` (kéo tay nắm) ⇒ lúc đang sắp xếp luôn là danh sách.
/// - Vuốt trái một hàng (kiểu Danh sách) / nhấn giữ ⇒ bỏ mục khỏi playlist. "Sắp xếp lại" (ngăn kéo `…`) bật chế độ sửa
///   của `List` ⇒ kéo tay nắm đổi thứ tự, "Xong" ở header để thoát. Header chỉ có quay lại + `…` (chuẩn màn danh sách).
/// - Ngăn kéo `…`: Kiểu hiển thị, Sắp xếp lại, Đổi tên, nhóm NSFW (bộ lọc NSFW của Kệ — `ShelfNsfwFilterDrawerRows`),
///   Xoá playlist (hỏi trước — `PlaylistManageAlertsModifier`).
/// - Mục hiện theo bộ lọc NSFW của Kệ (`ShelfNsfwFilterState`, đồng bộ công tắc NSFW chung): Không hiển thị NSFW ⇒ ẩn mục
///   của nguồn NSFW, Chỉ NSFW ⇒ chỉ mục của nguồn NSFW; xoá / đổi thứ tự theo **id** nên mục đang ẩn giữ nguyên chỗ.
/// - Phát (`PlaylistPlaybackLauncher`): hàng "Phát tất cả" / "Phát ngẫu nhiên" dưới đầu trang; chạm một mục ⇒ phát playlist
///   từ mục đó (tra theo id — vị trí trên màn ≠ vị trí trong `items`). Chỉ phát các mục đang hiện ("Chỉ NSFW" ⇒ hàng đợi
///   chỉ gồm mục NSFW). Mục đang phát của playlist này tô màu nhấn.
struct PlaylistDetailView: View {
    let playlistId: UUID

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var editMode: EditMode = .inactive
    @State private var showingMenu = false
    @State private var showingLayoutSheet = false
    @State private var renameTarget: Playlist? = nil
    @State private var renameText = ""
    @State private var deleteTarget: Playlist? = nil

    private var playlist: Playlist? { PlaylistRepository.shared.playlist(id: playlistId) }

    /// Scope kiểu hiển thị của một loại playlist.
    private static func layoutScope(_ kind: PlaylistKind) -> BookListLayoutScope {
        switch kind {
        case .audio: return .audio
        case .video: return .video
        }
    }

    var body: some View {
        let current = playlist
        Group {
            if let current {
                content(current)
            } else {
                missingState
            }
        }
        .backPageTitle(current?.name ?? "Playlist")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if editMode.isEditing {
                    Button("Xong") {
                        withAnimation { editMode = .inactive }
                    }
                    .headerTextButton()
                } else if current != nil {
                    Button {
                        showingMenu = true
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                            .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                    }
                    .accessibilityLabel("Tuỳ chọn playlist")
                }
            }
        }
        .sideDrawerMenu(isPresented: $showingMenu, title: "Tuỳ chọn playlist") {
            menuItems
        }
        .sheet(isPresented: $showingLayoutSheet) {
            Group {
                BookListLayoutSheet(scope: Self.layoutScope(current?.kind ?? .audio))
            }
            .appGlassSheet()
        }
        .playlistManageAlerts(
            renameTarget: $renameTarget,
            renameText: $renameText,
            deleteTarget: $deleteTarget,
            onDeleted: { dismiss() }
        )
    }

    // MARK: - Nội dung

    @ViewBuilder
    private func content(_ playlist: Playlist) -> some View {
        // Đọc trong `body` (Observation) ⇒ chọn ở ngăn kéo / sheet là vẽ lại theo bộ lọc, kiểu mới.
        let nsfwFilter = ShelfNsfwFilterState.shared.mode
        let items = nsfwFilter.visibleItems(of: playlist)
        let playingId = playingItemId(of: playlist)
        let scope = Self.layoutScope(playlist.kind)
        let layout = BookListLayoutPreferences.shared.layout(for: scope)
        let header = PlaylistDetailHeader(playlist: playlist, visibleItems: items, showsOnlyNsfw: nsfwFilter == .only)
        if layout.mode.isGrid && !editMode.isEditing && !items.isEmpty {
            grid(playlist, items: items, playingId: playingId, layout: layout, aspectRatio: scope.coverAspectRatio, header: header)
        } else {
            list(playlist, items: items, playingId: playingId, rowSize: layout.rowSize, header: header)
        }
    }

    private func list(
        _ playlist: Playlist,
        items: [PlaylistItem],
        playingId: UUID?,
        rowSize: BookListRowSize,
        header: PlaylistDetailHeader
    ) -> some View {
        List { Group {
            header
                .bookListPanelRowChrome()
            if items.isEmpty {
                emptyRow(playlist)
                    .bookListPanelRowChrome()
            } else {
                PlaylistPlayButtonsRow(isDisabled: editMode.isEditing) { shuffled in
                    play(playlist, from: nil, shuffled: shuffled)
                }
                .bookListPanelRowChrome()
                ForEach(Array(items.enumerated()), id: \.element.id) { offset, item in
                    Button {
                        guard !editMode.isEditing else { return }
                        play(playlist, from: item.id, shuffled: nil)
                    } label: {
                        PlaylistItemRow(
                            item: item,
                            kind: playlist.kind,
                            position: offset + 1,
                            isCurrent: item.id == playingId,
                            rowSize: rowSize
                        )
                    }
                    .buttonStyle(.plain)
                    .bookListPanelRow(rowSize)
                    .contextMenu { removeButton(item) }
                }
                .onDelete { offsets in
                    remove(Set(offsets.map { items[$0].id }))
                }
                .onMove { source, destination in
                    move(items, from: source, to: destination)
                }
            }
        }.glassSheetRows() }
        .listStyle(.plain)
        .environment(\.editMode, $editMode)
    }

    /// Kiểu Lưới / Chỉ bìa: đầu trang + hàng nút phát trải ngang, dưới là lưới thẻ (lề 16, khoảng cột 10 như lưới Kệ).
    private func grid(
        _ playlist: Playlist,
        items: [PlaylistItem],
        playingId: UUID?,
        layout: BookListLayout,
        aspectRatio: CGFloat,
        header: PlaylistDetailHeader
    ) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: layout.columns)
        return ScrollView {
            VStack(spacing: 8) {
                header
                PlaylistPlayButtonsRow(isDisabled: false) { shuffled in
                    play(playlist, from: nil, shuffled: shuffled)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)

            LazyVGrid(columns: columns, alignment: .leading, spacing: layout.mode == .coverOnly ? 10 : 14) {
                ForEach(Array(items.enumerated()), id: \.element.id) { offset, item in
                    Button {
                        play(playlist, from: item.id, shuffled: nil)
                    } label: {
                        PlaylistItemGridCard(
                            item: item,
                            kind: playlist.kind,
                            position: offset + 1,
                            mode: layout.mode,
                            aspectRatio: aspectRatio,
                            isCurrent: item.id == playingId
                        )
                    }
                    .buttonStyle(.plain)
                    .contextMenu { removeButton(item) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
    }

    private func removeButton(_ item: PlaylistItem) -> some View {
        Button(role: .destructive) {
            remove([item.id])
        } label: {
            Label("Xoá khỏi playlist", systemImage: "trash")
        }
    }

    private func emptyRow(_ playlist: Playlist) -> some View {
        let kind = playlist.kind
        let title: String
        let hint: String
        if !playlist.items.isEmpty {
            // Có mục nhưng bộ lọc NSFW đang ẩn hết.
            title = "Không có \(kind.itemNoun) nào để hiện"
            hint = "Các mục đang bị ẩn theo bộ lọc NSFW. Đổi bộ lọc ở ngăn kéo …"
        } else {
            title = "Playlist chưa có \(kind.itemNoun) nào"
            switch kind {
            case .audio:
                hint = "Thêm bài từ màn nghe (ngăn kéo …, nút thêm vào playlist, nhấn giữ một bài ở trang Danh sách) hoặc nhấn giữ album trên kệ để thêm cả album."
            case .video:
                hint = "Thêm tập từ màn xem phim (ngăn kéo …, nhấn giữ một tập) hoặc nhấn giữ phim trên kệ để thêm cả phim."
            }
        }
        return VStack(spacing: 8) {
            Text(title)
                .font(.headline)
            Text(hint)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    private var missingState: some View {
        VStack(spacing: 12) {
            Image(systemName: "music.note.list")
                .font(.system(size: 48, weight: .light))
                .foregroundColor(.secondary)
            Text("Playlist không còn nữa")
                .font(.headline)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Ngăn kéo

    @ViewBuilder
    private var menuItems: some View {
        if let current = playlist {
            SideDrawerActionRow("Kiểu hiển thị", systemImage: "square.grid.2x2") { showingLayoutSheet = true }
            if current.items.count > 1 {
                SideDrawerActionRow("Sắp xếp lại", systemImage: "arrow.up.arrow.down") {
                    withAnimation { editMode = .active }
                }
            }
            SideDrawerActionRow("Đổi tên", systemImage: "pencil") {
                renameText = current.name
                renameTarget = current
            }
            ShelfNsfwFilterDrawerRows()
            SideDrawerDivider()
            SideDrawerActionRow("Xoá playlist", systemImage: "trash", role: .destructive) {
                deleteTarget = current
            }
        }
    }

    // MARK: - Thao tác

    /// `shuffled`: "Phát tất cả" (`false`) / "Phát ngẫu nhiên" (`true`); chạm một mục (`nil`) — nhạc giữ xáo đang dùng,
    /// phim phát theo thứ tự. "Chỉ NSFW" ⇒ hàng đợi chỉ gồm các mục đang hiện.
    private func play(_ playlist: Playlist, from itemId: UUID?, shuffled: Bool?) {
        PlaylistPlaybackLauncher.play(
            playlist,
            startingAt: itemId,
            shuffled: shuffled,
            onlyNsfw: ShelfNsfwFilterState.shared.mode == .only,
            modelContainer: modelContext.container
        )
    }

    /// Mục đang phát nếu playlist này đang được phát (theo loại).
    private func playingItemId(of playlist: Playlist) -> UUID? {
        let coordinator = PlaylistPlaybackCoordinator.shared
        let queue = playlist.kind == .audio ? coordinator.audioQueue : coordinator.videoQueue
        guard let queue, queue.playlistId == playlist.id else { return nil }
        return queue.currentItemId
    }

    private func remove(_ ids: Set<UUID>) {
        if case .failure(let error) = PlaylistCoordinator.shared.removeItems(ids: ids, from: playlistId) {
            ToastManager.shared.show(message: error.localizedDescription, type: .error)
        }
    }

    /// `IndexSet` là vị trí trong danh sách **đang hiện** ⇒ đổi thành thứ tự id rồi giao coordinator.
    private func move(_ items: [PlaylistItem], from source: IndexSet, to destination: Int) {
        var orderedIds = items.map(\.id)
        orderedIds.move(fromOffsets: source, toOffset: destination)
        if case .failure(let error) = PlaylistCoordinator.shared.reorderItems(in: playlistId, orderedIds: orderedIds) {
            ToastManager.shared.show(message: error.localizedDescription, type: .error)
        }
    }
}
