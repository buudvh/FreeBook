import SwiftUI

/// Trang "Danh sách model" của một provider (mockup khung 2): chạm tên để chọn, thùng rác để xoá, kéo ≡ để đổi chỗ, chọn
/// nhiều để xoá một lượt, xoá nhầm thì hoàn tác. Menu chọn model trong khung chat xếp đúng theo thứ tự này.
struct AIModelListView: View {
    @Binding var list: AIModelList
    let providerName: String
    let isLoadDisabled: Bool
    let load: () async throws -> [String]

    @State private var isPicking = false
    @State private var picked: Set<String> = []
    @State private var undo: Undo?
    @State private var showsAddAlert = false
    @State private var newModelName = ""

    /// Bản danh sách trước lần xoá gần nhất.
    private struct Undo {
        let list: AIModelList
        let message: String
    }

    var body: some View {
        List { Group {
            Section {
                if list.models.isEmpty {
                    Text("Chưa có model. Bấm \"Load từ API\" hoặc dấu + để thêm.")
                        .foregroundColor(.secondary)
                }
                ForEach(list.models, id: \.self) { row($0) }
                    .onMove { source, destination in
                        list.move(from: source, to: destination)
                        undo = nil
                    }
                    .moveDisabled(isPicking)
            } footer: {
                Text("Chạm tên để chọn. Kéo ba gạch bên phải để đổi chỗ. Menu chọn model trong khung chat xếp theo thứ tự này.")
            }
        }.glassSheetRows() }
        // Luôn ở chế độ sửa để tay kéo ≡ có mặt sẵn, không cần bấm thêm nút Sửa.
        .environment(\.editMode, .constant(.active))
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .backPageTitle("Danh sách model")
        .aiModelPickerHost()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showsAddAlert = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                        .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Thêm model")
            }
        }
        .alert("Thêm model", isPresented: $showsAddAlert) {
            TextField("Tên model", text: $newModelName)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            Button("Huỷ", role: .cancel) { newModelName = "" }
            Button("Thêm") {
                list.append([newModelName])
                newModelName = ""
            }
        } message: {
            Text("Nhập đúng tên model mà \(providerName) dùng.")
        }
    }

    private func row(_ model: String) -> some View {
        let isSelected = model == list.selected
        let isPicked = picked.contains(model)
        return HStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: isPicking ? (isPicked ? "checkmark.circle.fill" : "circle") : "checkmark")
                    .font(.system(size: isPicking ? 20 : 15, weight: .semibold))
                    .foregroundColor(isPicking ? (isPicked ? .red : .secondary) : .purple)
                    .opacity(isPicking || isSelected ? 1 : 0)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model)
                        .fontWeight(isSelected ? .semibold : .regular)
                        .foregroundColor(isSelected ? .purple : .primary)
                    if isSelected {
                        note("Đang chọn")
                    } else if list.isMissingFromLastLoad(model) {
                        note("Không có trong lần Load gần nhất")
                    }
                }
                Spacer(minLength: 4)
            }
            .contentShape(Rectangle())
            .onTapGesture { tap(model) }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)

            Button { delete([model]) } label: {
                Image(systemName: "trash")
                    .foregroundColor(.red)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .opacity(isPicking ? 0 : 1)
            .disabled(isPicking)
            .accessibilityLabel("Xoá \(model)")
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundColor(.secondary)
    }

    /// Thanh dưới cao cố định: dòng hoàn tác luôn giữ chỗ, chỉ hiện chữ sau khi xoá.
    private var bottomBar: some View {
        VStack(spacing: 8) {
            HStack {
                Text(undo?.message ?? " ")
                    .lineLimit(1)
                Spacer()
                Button("Hoàn tác") {
                    if let undo { list = undo.list }
                    undo = nil
                }
                .fontWeight(.semibold)
            }
            .font(.subheadline)
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(Color(uiColor: .tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
            .opacity(undo == nil ? 0 : 1)
            .disabled(undo == nil)
            .accessibilityHidden(undo == nil)

            HStack(spacing: 10) {
                if isPicking {
                    Button("Huỷ") { endPicking() }
                        .frame(maxWidth: .infinity)
                    Button("Xoá \(picked.count) model", role: .destructive) {
                        delete(picked)
                        endPicking()
                    }
                    .frame(maxWidth: .infinity)
                    .disabled(picked.isEmpty)
                } else {
                    AIModelLoadButton(list: $list, load: load)
                        .disabled(isLoadDisabled)
                        .frame(maxWidth: .infinity)
                    Button("Chọn nhiều để xoá", role: .destructive) { isPicking = true }
                        .frame(maxWidth: .infinity)
                        .disabled(list.models.isEmpty)
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .font(.subheadline)
        }
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.vertical, 8)
    }

    private func tap(_ model: String) {
        if isPicking {
            if picked.remove(model) == nil { picked.insert(model) }
        } else {
            list.select(model)
        }
    }

    private func delete(_ models: Set<String>) {
        guard !models.isEmpty else { return }
        let before = list
        withAnimation { list.remove(models) }
        undo = Undo(list: before, message: models.count == 1 ? "Đã xoá \(models.first ?? "")" : "Đã xoá \(models.count) model")
    }

    private func endPicking() {
        isPicking = false
        picked = []
    }
}
