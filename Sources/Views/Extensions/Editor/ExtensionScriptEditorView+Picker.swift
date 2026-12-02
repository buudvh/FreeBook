import SwiftUI

/// Sheet chọn file script + bộ lọc tìm kiếm, tách khỏi `ExtensionScriptEditorView` để file gốc
/// (đang vượt baseline dòng) chỉ giảm đi.
extension ExtensionScriptEditorView {
    internal var filteredScriptFiles: [ScriptFileInfo] {
        let trimmed = scriptSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return scriptFiles }
        return scriptFiles.filter { file in
            file.fileName.lowercased().contains(trimmed) || file.displayName.lowercased().contains(trimmed)
        }
    }

    internal var scriptPickerSheetView: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Search Bar
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Tìm kiếm script (ví dụ: search, libs, json)...", text: $scriptSearchText)
                        .textFieldStyle(.plain)
                        .submitLabel(.search)
                    if !scriptSearchText.isEmpty {
                        Button(action: { scriptSearchText = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color(uiColor: .tertiarySystemFill))
                .cornerRadius(10)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                Divider()

                if filteredScriptFiles.isEmpty {
                    VStack(spacing: 12) {
                        Spacer()
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary)
                        Text("Không tìm thấy script phù hợp với '\(scriptSearchText)'")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                } else {
                    pickerList
                }
            }
            .pageTitle("Chọn Script")
            // Cao vừa nội dung (1.3.1209, anh Bửu: "sửa luôn tất cả sheet … lần sau mở thẳng theo chiều cao"; trước là nửa
            // màn). Lần đầu 650 (tính theo phần tử): tiêu đề 56 · ô tìm 58 (10 + 22 + 10 + lề 8 × 2) · vạch 1 · ~10 script ×
            // 50 = 500 · vạch home 34 ≈ 649. Đo khung cuộn của danh sách (ô tìm nằm ngoài khung); không có script khớp ⇒
            // không có danh sách để đo. Từ lần sau mở đúng số đã nhớ, không đổi nấc khi đang mở.
            .fittedSheet("Chọn script của tiện ích", fallbackHeight: 650)
            .presentationDragIndicator(.visible)
        }
    }

    private var pickerList: some View {
        List { Group {
            ForEach(filteredScriptFiles) { file in
                let isSelected = file.id == selectedScriptId
                let isModified = (isSelected && hasUnsavedChanges) || modifiedFileIds.contains(file.id)

                Button(action: {
                    switchScript(to: file)
                    showingScriptPickerSheet = false
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: file.isPluginJson ? "gearshape.doc.fill" : "curlybraces")
                            .font(.system(size: 16))
                            .foregroundColor(file.isPluginJson ? .orange : (isSelected ? .accentColor : .secondary))
                            .frame(width: 24)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(file.displayName)
                                    .font(.system(size: 15, weight: isSelected ? .bold : .medium))
                                    .foregroundColor(.primary)

                                if isModified {
                                    Circle()
                                        .fill(Color.orange)
                                        .frame(width: 6, height: 6)
                                }
                            }

                            if file.fileName != file.displayName {
                                Text(file.fileName)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }

                        Spacer()

                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }.glassSheetRows() }
        .listStyle(.plain)
    }
}
