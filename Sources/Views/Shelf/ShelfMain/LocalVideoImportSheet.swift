import SwiftUI

/// Sheet xác nhận "Nhập phim" (mockup đã duyệt): tên phim sửa được, dòng "N file → 1 phim, xếp theo tên file" và danh
/// sách "Tập N · tên file" theo thứ tự sẽ nhập.
///
/// Không có nút "Huỷ": vuốt xuống là bỏ. Sheet tự gọi `onDiscard` khi biến mất mà chưa bấm "Nhập", nên các file đã nhận
/// luôn được dọn dù đóng bằng cách nào. **Sheet đo trước** (1.3.1199, `.glassPremeasuredSheet`): thân là `VStack` các ô.
struct LocalVideoImportSheet: View {
    let plan: LocalVideoImportPlan
    let onConfirm: (String) -> Void
    let onDiscard: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions
    @State private var title: String
    @State private var didConfirm = false

    init(plan: LocalVideoImportPlan, onConfirm: @escaping (String) -> Void, onDiscard: @escaping () -> Void) {
        self.plan = plan
        self.onConfirm = onConfirm
        self.onDiscard = onDiscard
        _title = State(initialValue: plan.defaultTitle)
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSheetTitleBar("Nhập phim") {
                Button("Nhập") {
                    didConfirm = true
                    onConfirm(trimmedTitle)
                    close()
                }
                .headerTextButton()
                .disabled(trimmedTitle.isEmpty)
            }
            GlassSheetSection("Phim") {
                TextField("Tên phim", text: $title)
                    .textInputAutocapitalization(.sentences)
                    .glassSheetCell()
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(plan.episodes.count) file → 1 phim, xếp theo tên file")
                    if plan.skippedCount > 0 {
                        Text("Bỏ qua \(plan.skippedCount) file không hỗ trợ (chỉ MP4/MOV/M4V)")
                            .foregroundStyle(.secondary)
                    }
                }
                .glassSheetCell()
                LabeledContent("Dung lượng", value: ByteCountFormatter.string(fromByteCount: plan.totalBytes, countStyle: .file))
                    .glassSheetCell()
            }
            GlassSheetSection("Tập") {
                ForEach(plan.episodes) { episode in
                    episodeRow(episode)
                        .glassSheetCell()
                }
            }
        }
        .glassSheetContentPadding()
        .onDisappear {
            if !didConfirm {
                onDiscard()
            }
        }
    }

    /// Sheet đo trước ⇒ nơi trình bày đóng (có `onDismiss`); đường `.sheet` cũ ⇒ `dismiss()` của SwiftUI.
    private func close() {
        if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() }
    }

    private func episodeRow(_ episode: LocalVideoImportPlan.Episode) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Tập \(episode.id + 1) · \(episode.fileName)")
                .font(.headline)
                .lineLimit(2)
            Text(ByteCountFormatter.string(fromByteCount: episode.bytes, countStyle: .file))
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }
}
