import SwiftUI

/// Sheet "Thêm vào playlist" dùng chung cho mọi lối (bài / tập đang phát, nhấn giữ hoặc icon cuối hàng của một bài / tập,
/// nhấn giữ album / phim trên Kệ, ⋮ / icon của item danh sách chưa mở — xem `PlaylistAddRequest`): mô tả mục sắp thêm, hàng "Tạo playlist mới" (tạo xong thêm luôn) và các playlist **cùng loại** (mới sửa
/// trước). Chạm một playlist ⇒ thêm (bỏ mục trùng), đóng sheet, toast "Đã thêm N mục vào <tên>" / "Đã có sẵn trong <tên>".
///
/// Không có nút chỉ để đóng: vuốt xuống. Mở được từ màn trình bày bằng UIKit (màn nghe, màn xem phim); toast ở cửa sổ riêng
/// nên vẫn hiện trên chúng.
///
/// **Sheet đo trước** (1.3.1196, đợt 2 "hết giật sheet"): mọi chỗ mở dùng `.glassPremeasuredSheet(item:key: "Thêm vào
/// playlist")` ⇒ trượt lên đúng chiều cao ngay lần đầu dù số playlist đổi. Vì thế thân là `VStack` các ô (không
/// `NavigationStack` / `List`), đóng bằng `close()`.
struct PlaylistAddSheet: View {
    let request: PlaylistAddRequest
    /// Đã thêm xong (sheet tự đóng). Chế độ chọn nhiều của Kệ dùng để thoát khi sheet đóng hẳn; lối khác để `nil`.
    var onAdded: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions
    @AppStorage(RepositoryFilterPolicy.includeNsfwDefaultsKey) private var includeNsfw = false
    @State private var showingCreateAlert = false
    @State private var newName = ""

    private var targets: [Playlist] {
        PlaylistRepository.shared.playlists(of: request.kind).sorted { $0.updatedAt > $1.updatedAt }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSheetTitleBar("Thêm vào playlist")
            summaryRow
                .glassSheetCell()
            GlassSheetSection("Playlist \(request.kind.title.lowercased())") {
                Button {
                    newName = ""
                    showingCreateAlert = true
                } label: {
                    Label("Tạo playlist mới", systemImage: "plus.circle.fill")
                        .foregroundColor(.accentColor)
                        .glassSheetCell()
                }
                .buttonStyle(.plain)
                ForEach(targets) { playlist in
                    playlistRow(playlist)
                }
            }
        }
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .alert("Playlist mới", isPresented: $showingCreateAlert) {
            TextField("Tên playlist", text: $newName)
                .textInputAutocapitalization(.sentences)
            Button("Tạo") { createAndAdd() }
            Button("Hủy", role: .cancel) { newName = "" }
        } message: {
            Text("\(request.kind.countLabel(request.items.count)) sẽ được thêm vào playlist vừa tạo.")
        }
    }

    private var summaryRow: some View {
        HStack(spacing: 12) {
            PlaylistCoverMosaicView(items: request.items, kind: request.kind, size: 48, cornerRadius: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(request.summary)
                    .font(.headline)
                    .lineLimit(2)
                Text(request.kind.countLabel(request.items.count))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private func playlistRow(_ playlist: Playlist) -> some View {
        // Bìa thu nhỏ bỏ mục của nguồn NSFW khi công tắc tắt, như thẻ ở tab Playlist.
        let coverItems = PlaylistRepository.visibleItems(of: playlist, includeNsfw: includeNsfw)
        return Button {
            add(to: playlist.id)
        } label: {
            HStack(spacing: 12) {
                PlaylistCoverMosaicView(items: coverItems, kind: playlist.kind, size: 44, cornerRadius: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(playlist.name)
                        .font(.body)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Text(playlist.kind.countLabel(playlist.items.count))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer(minLength: 0)
            }
            .glassSheetCell()
        }
        .buttonStyle(.plain)
    }

    // MARK: - Thao tác

    private func createAndAdd() {
        let name = newName
        newName = ""
        switch PlaylistCoordinator.shared.create(name: name, kind: request.kind) {
        case .success(let playlist):
            add(to: playlist.id)
        case .failure(let error):
            ToastManager.shared.show(message: error.localizedDescription, type: .error)
        }
    }

    private func add(to playlistId: UUID) {
        switch PlaylistCoordinator.shared.add(request.items, to: playlistId) {
        case .success(let outcome):
            close()
            if outcome.added > 0 {
                ToastManager.shared.show(message: "Đã thêm \(outcome.added) mục vào \(outcome.playlist.name)", type: .success)
            } else {
                ToastManager.shared.show(message: "Đã có sẵn trong \(outcome.playlist.name)", type: .info)
            }
            onAdded?()
        case .failure(let error):
            ToastManager.shared.show(message: error.localizedDescription, type: .error)
        }
    }

    /// Sheet đo trước ⇒ nơi trình bày đóng (có `onDismiss`); đường `.sheet` cũ ⇒ `dismiss()` của SwiftUI.
    private func close() {
        if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() }
    }
}
