import SwiftUI

/// Sheet "Playlist mới" của nút "+" nổi ở tab Playlist: nhập tên + chọn loại (Nhạc / Video; mặc định theo chip đang chọn).
/// "Tạo" ở header; không có nút chỉ để đóng — vuốt xuống, đã gõ tên thì hỏi bỏ (`confirmDiscardOnSwipe`).
/// **Sheet đo trước** (1.3.1197, `.glassPremeasuredSheet`): thân là `VStack` các ô, đóng bằng `close()`.
struct PlaylistCreateSheet: View {
    /// Chạy sau khi tạo xong (tab chuyển chip sang loại vừa tạo).
    let onCreated: (Playlist) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions
    @State private var name = ""
    @State private var kind: PlaylistKind
    @FocusState private var isNameFocused: Bool

    init(initialKind: PlaylistKind, onCreated: @escaping (Playlist) -> Void = { _ in }) {
        self.onCreated = onCreated
        _kind = State(initialValue: initialKind)
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSheetTitleBar("Playlist mới") {
                Button("Tạo", action: create)
                    .headerTextButton()
                    .disabled(trimmedName.isEmpty)
            }
            GlassSheetSection("Tên") {
                TextField("Tên playlist", text: $name)
                    .textInputAutocapitalization(.sentences)
                    .focused($isNameFocused)
                    .submitLabel(.done)
                    .onSubmit(create)
                    .glassSheetCell()
            }
            GlassSheetSection("Loại") {
                Picker("Loại", selection: $kind) {
                    ForEach(PlaylistKind.allCases) { kind in
                        Text(kind.title).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .glassSheetCell()
            }
        }
        .glassSheetContentPadding()
        .confirmDiscardOnSwipe(isDirty: !trimmedName.isEmpty)
        .onAppear { isNameFocused = true }
    }

    private func create() {
        guard !trimmedName.isEmpty else { return }
        switch PlaylistCoordinator.shared.create(name: name, kind: kind) {
        case .success(let playlist):
            ToastManager.shared.show(message: "Đã tạo playlist \(playlist.name)", type: .success)
            onCreated(playlist)
            close()
        case .failure(let error):
            ToastManager.shared.show(message: error.localizedDescription, type: .error)
        }
    }

    /// Sheet đo trước ⇒ nơi trình bày đóng (có `onDismiss`); đường `.sheet` cũ ⇒ `dismiss()` của SwiftUI.
    private func close() {
        if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() }
    }
}
