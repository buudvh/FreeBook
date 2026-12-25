import SwiftUI

/// Bảng tick chọn model sau khi "Load từ API" (mockup khung 3): model đã có thì khoá, model mới tick để thêm vào cuối danh
/// sách, model có vẻ không để chat gom vào nhóm gập.
struct AIModelPickerSheet: View {
    let fetched: [String]
    let existing: [String]
    let onAdd: ([String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var picked: Set<String> = []
    @State private var searchText = ""
    @State private var showsNonChat = false

    var body: some View {
        let shown = fetched.filter { searchText.isEmpty || $0.localizedCaseInsensitiveContains(searchText) }
        let have = shown.filter(existing.contains)
        let missing = shown.filter { !existing.contains($0) }
        let chat = missing.filter(AIModelNameClassifier.isLikelyChat)
        let nonChat = missing.filter { !AIModelNameClassifier.isLikelyChat($0) }

        NavigationStack {
            List { Group {
                if !have.isEmpty {
                    Section("Đang có trong danh sách") {
                        ForEach(have, id: \.self) { row($0, isLocked: true) }
                    }
                }
                if !chat.isEmpty {
                    Section("Chưa có") {
                        ForEach(chat, id: \.self) { row($0, isLocked: false) }
                    }
                }
                if !nonChat.isEmpty {
                    Section {
                        // Đang tìm thì mở sẵn để kết quả không bị giấu trong nhóm gập.
                        DisclosureGroup(isExpanded: searchText.isEmpty ? $showsNonChat : .constant(true)) {
                            ForEach(nonChat, id: \.self) { row($0, isLocked: false) }
                        } label: {
                            Text("Model tạo ảnh, giọng, embedding (\(nonChat.count))")
                        }
                    } header: {
                        Text("Có vẻ không dùng để chat")
                    }
                }
                if shown.isEmpty {
                    Text("Không có model nào khớp.")
                        .foregroundColor(.secondary)
                }
            }.glassSheetRows() }
            .searchable(
                text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Tìm model"
            )
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .safeAreaInset(edge: .bottom) {
                Button(picked.isEmpty ? "Tick model muốn thêm" : "Thêm \(picked.count) model vào cuối danh sách") {
                    onAdd(fetched.filter(picked.contains))
                    dismiss()
                }
                .buttonStyle(.appFilled(.purple))
                .disabled(picked.isEmpty)
                .padding(.horizontal, HeaderMetrics.horizontalMargin)
                .padding(.vertical, 10)
            }
            .pageTitle("Chọn model muốn thêm")
            .presentationDragIndicator(.visible)
        }
    }

    private func row(_ model: String, isLocked: Bool) -> some View {
        let isOn = isLocked || picked.contains(model)
        return Button {
            if picked.remove(model) == nil { picked.insert(model) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundColor(isOn ? .purple : .secondary)
                Text(model)
                    .foregroundColor(.primary)
                Spacer(minLength: 4)
                if isLocked {
                    Text("Đang có")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
