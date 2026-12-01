import SwiftUI

/// Sheet xác nhận "Nhập phim" (mockup đã duyệt): tên phim sửa được, dòng "N file → 1 phim, xếp theo tên file" và danh
/// sách "Tập N · tên file" theo thứ tự sẽ nhập.
///
/// Không có nút "Huỷ": vuốt xuống là bỏ. Sheet tự gọi `onDiscard` khi biến mất mà chưa bấm "Nhập", nên các file đã nhận
/// luôn được dọn dù đóng bằng cách nào.
struct LocalVideoImportSheet: View {
    let plan: LocalVideoImportPlan
    let onConfirm: (String) -> Void
    let onDiscard: () -> Void

    @Environment(\.dismiss) private var dismiss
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
        NavigationStack {
            List { Group {
                Section {
                    TextField("Tên phim", text: $title)
                        .textInputAutocapitalization(.sentences)
                    Text("\(plan.episodes.count) file → 1 phim, xếp theo tên file")
                    if plan.skippedCount > 0 {
                        Text("Bỏ qua \(plan.skippedCount) file không hỗ trợ (chỉ MP4/MOV/M4V)")
                            .foregroundStyle(.secondary)
                    }
                    LabeledContent("Dung lượng", value: ByteCountFormatter.string(fromByteCount: plan.totalBytes, countStyle: .file))
                } header: {
                    Text("Phim")
                }

                Section {
                    ForEach(plan.episodes) { episode in
                        episodeRow(episode)
                    }
                } header: {
                    Text("Tập")
                }
            }.glassSheetRows() }
            .listStyle(.insetGrouped)
            .pageTitle("Nhập phim")
            // Cao vừa nội dung (1.3.1170; cơ chế chuẩn `.fittedSheet` từ 1.3.1191); chưa đo được thì giữ nấc cũ.
            .fittedSheet("Nhập phim", fallbackDetent: .large)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Nhập") {
                        didConfirm = true
                        onConfirm(trimmedTitle)
                        dismiss()
                    }
                    .headerTextButton()
                    .disabled(trimmedTitle.isEmpty)
                }
            }
        }
        .presentationDragIndicator(.visible)
        .onDisappear {
            if !didConfirm {
                onDiscard()
            }
        }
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
