import SwiftUI
import UniformTypeIdentifiers

struct JunkFilterManagementView: View {
    struct ExportDocument: Identifiable {
        var id: String { url.absoluteString }
        let url: URL
    }

    @ObservedObject var manager = JunkFilterManager.shared
    @Environment(\.dismiss) var dismiss

    @State private var searchText = ""
    @State private var showingEditSheet = false
    @State private var selectedRule: JunkFilterRule? = nil
    @State private var patternInput = ""
    @State private var replacementInput = ""
    @State private var isRegexInput = false
    @State private var isEnabledInput = true

    @State private var showingFileImporter = false
    @State private var showingClearAlert = false
    @State private var showingOptionsMenu = false // Ngăn kéo "…"
    @State private var exportDocumentToShare: ExportDocument? = nil

    @State private var alertMessage = ""
    @State private var showingAlert = false

    /// Tự giữ `editMode` thay vì dùng `EditButton()`: nút đó không đặt được trong `Menu` với nhãn tiếng
    /// Việt, và `Menu` cần đọc được trạng thái để đổi nhãn "Sắp xếp lại" ⇄ "Xong sắp xếp".
    @State private var editMode: EditMode = .inactive

    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Cung mot cau chu voi cac danh sach khac: dang loc thi noi ro thu tu khong con la thu tu ap dung.
    private var listHeader: String {
        isSearching
            ? "\(filteredRules.count)/\(manager.rules.count) quy tắc khớp — thứ tự áp dụng chỉ đúng khi không tìm kiếm"
            : "Danh sách quy tắc (\(manager.rules.count)), áp dụng từ trên xuống"
    }

    private var filteredRules: [JunkFilterRule] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return manager.rules
        } else {
            return manager.rules.filter { $0.pattern.localizedCaseInsensitiveContains(trimmed) }
        }
    }

    var body: some View {
        List { Group {
            Section {
                Text("Các từ và biểu thức trong danh sách này sẽ bị tự động xoá khỏi văn bản gốc trước khi tiến hành chuẩn hoá và dịch chương.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            if manager.rules.isEmpty {
                Section {
                    HStack {
                        Spacer()
                        VStack(spacing: 8) {
                            Image(systemName: "trash.slash")
                                .font(.largeTitle)
                                .foregroundColor(.secondary)
                            Text("Chưa có quy tắc lọc rác nào")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 24)
                }
            } else {
                Section(header: Text(listHeader)) {
                    if isSearching {
                        // Danh sach da bi loc: `IndexSet` cua `onMove` tro vao mang **da loc** nen ap len
                        // `manager.rules` se doi cho sai rule — thu tu lai la thu tu ap dung. Xoa thi an
                        // toan vi da map qua `filteredRules[index]` roi xoa theo `id`.
                        ForEach(filteredRules) { rule in
                            ruleRow(for: rule)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        manager.deleteRule(id: rule.id)
                                    } label: {
                                        Label("Xoá", systemImage: "trash")
                                    }
                                }
                        }
                    } else {
                        ForEach(filteredRules) { rule in
                            ruleRow(for: rule)
                        }
                        .onDelete(perform: deleteRules)
                        .onMove(perform: moveRules)
                    }
                }
            }
        }.glassSheetRows() }
        // "Thêm quy tắc" là nút "+" nổi góc dưới phải như các màn danh sách khác (trước đây là mục đầu ngăn kéo).
        .floatingAddButton("Thêm quy tắc") { prepareForAdd() }
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Tìm từ lọc rác...")
        .environment(\.editMode, $editMode)
        .onChange(of: isSearching) { _, searching in
            // Đang lọc thì thứ tự hiện ra không phải thứ tự áp dụng nên kéo-thả bị chặn; phải rời chế độ
            // sắp xếp, nếu không List kẹt ở edit mode mà mục thoát trong menu đã bị ẩn.
            if searching { editMode = .inactive }
        }
        .backPageTitle("Quản lý lọc rác")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: { showingOptionsMenu = true }) {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                        .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Tùy chọn")
            }
        }
        .sideDrawerMenu(isPresented: $showingOptionsMenu, title: "Quản lý lọc rác") {
            if !isSearching {
                SideDrawerActionRow(
                    editMode == .active ? "Xong sắp xếp" : "Sắp xếp lại",
                    systemImage: editMode == .active ? "checkmark" : "arrow.up.arrow.down"
                ) { toggleReordering() }
                SideDrawerDivider()
            }
            // Không có popup chọn cách nhập: lọc rác chỉ thêm mẫu chưa có (anh Bửu chốt), chọn file là nhập luôn.
            SideDrawerActionRow("Nhập cấu hình (JSON)", systemImage: "square.and.arrow.down") { showingFileImporter = true }
            SideDrawerActionRow("Xuất cấu hình (JSON)", systemImage: "square.and.arrow.up") { exportRules() }
            SideDrawerDivider()
            SideDrawerActionRow("Xóa tất cả quy tắc", systemImage: "trash", role: .destructive) { showingClearAlert = true }
        }
        .sheet(isPresented: $showingEditSheet) {
            Group {
                editRuleSheet
            }
            .appGlassSheet()
        }
        .background(
            DocumentPickerPresenter(
                isPresented: $showingFileImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false,
                onPick: { urls in importPickedFile(urls) },
                onCancel: nil
            )
        )
        .alert("Xóa Tất Cả Quy Tắc", isPresented: $showingClearAlert) {
            Button("Hủy", role: .cancel) {}
            Button("Xóa toàn bộ", role: .destructive) {
                manager.clearAllRules()
                ToastManager.shared.show(message: "Đã xóa toàn bộ quy tắc lọc rác.", type: .info)
            }
        } message: {
            Text("Bạn có chắc chắn muốn xóa toàn bộ danh sách quy tắc lọc rác không? Thao tác này không thể hoàn tác.")
        }
        .alert("Thông báo", isPresented: $showingAlert) {
            Button("Đóng", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
        .sheet(item: $exportDocumentToShare) { doc in
            ShareSheet(activityItems: [doc.url]) { _, completed, _, error in
                if completed {
                    ToastManager.shared.show(message: "Xuất cấu hình lọc rác thành công!", type: .success)
                } else if let error = error {
                    ToastManager.shared.show(message: "Lỗi chia sẻ: \(error.localizedDescription)", type: .error)
                }
            }
        }
    }

    @ViewBuilder
    private func ruleRow(for rule: JunkFilterRule) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("\"\(rule.pattern)\"")
                        .font(.system(.body, design: .monospaced))
                        .fontWeight(.semibold)
                        .foregroundColor(rule.isEnabled ? .primary : .secondary)

                    if rule.isRegex {
                        Text("Regex")
                            .font(.caption2)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.purple.opacity(0.12))
                            .foregroundColor(.purple)
                            .cornerRadius(4)
                    }
                }

                if !rule.replacement.isEmpty {
                    Text("Thay thế bằng: \"\(rule.replacement)\"")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            // Chạm thân hàng ⇒ sheet sửa (không còn bút chì — anh Bửu: "click vào hàng … hiển thị màn hình edit").
            // Chỉ gắn vào khối chữ để `Toggle` vẫn gạt riêng được; đang kéo sắp xếp thì không mở sheet.
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                guard editMode != .active else { return }
                prepareForEdit(rule)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: "Sửa") { prepareForEdit(rule) }

            Toggle("", isOn: Binding(
                get: { rule.isEnabled },
                set: { newValue in
                    var updated = rule
                    updated.isEnabled = newValue
                    manager.updateRule(updated)
                }
            ))
            .labelsHidden()
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var editRuleSheet: some View {
        NavigationStack {
            Form { Group {
                Section(header: Text("Thông tin quy tắc lọc rác")) {
                    TextField("Từ / Chuỗi cần xoá khỏi văn bản gốc", text: $patternInput)
                        .textInputAutocapitalization(.never)

                    TextField("Chuỗi thay thế (để trống để xoá hẳn)", text: $replacementInput)
                        .textInputAutocapitalization(.never)

                    Toggle("Biểu thức chính quy (Regex)", isOn: $isRegexInput)
                    Toggle("Kích hoạt quy tắc", isOn: $isEnabledInput)
                }
            }.glassSheetRows() }
            .pageTitle(selectedRule == nil ? "Thêm từ lọc rác" : "Sửa từ lọc rác")
            // Cao vừa nội dung (1.3.1209, anh Bửu: "sửa luôn tất cả sheet … lần sau mở thẳng theo chiều cao"; trước cố
            // định 320). Lần đầu 320 (tính theo phần tử): tiêu đề 56 · khoảng trên 20 · tiêu đề nhóm 35 · 2 ô nhập + 2
            // công tắc × 44 · vạch home 34 ≈ 321. Từ lần sau: số đã nhớ; không đổi nấc khi đang mở.
            .fittedSheet("Thêm / Sửa từ lọc rác", fallbackHeight: 320)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        saveRule()
                    }
                    .headerTextButton()
                    .disabled(patternInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private func deleteRules(at offsets: IndexSet) {
        for index in offsets {
            let rule = filteredRules[index]
            manager.deleteRule(id: rule.id)
        }
    }

    private func moveRules(from source: IndexSet, to destination: Int) {
        manager.moveRules(from: source, to: destination)
    }

    private func toggleReordering() {
        editMode = editMode == .active ? .inactive : .active
    }

    private func prepareForAdd() {
        selectedRule = nil
        patternInput = ""
        replacementInput = ""
        isRegexInput = false
        isEnabledInput = true
        showingEditSheet = true
    }

    private func prepareForEdit(_ rule: JunkFilterRule) {
        selectedRule = rule
        patternInput = rule.pattern
        replacementInput = rule.replacement
        isRegexInput = rule.isRegex
        isEnabledInput = rule.isEnabled
        showingEditSheet = true
    }

    private func saveRule() {
        let pattern = patternInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pattern.isEmpty else { return }

        if let rule = selectedRule {
            var updated = rule
            updated.pattern = pattern
            updated.replacement = replacementInput
            updated.isRegex = isRegexInput
            updated.isEnabled = isEnabledInput
            manager.updateRule(updated)
        } else {
            let newRule = JunkFilterRule(pattern: pattern, replacement: replacementInput, isRegex: isRegexInput, isEnabled: isEnabledInput)
            manager.addRule(pattern: newRule.pattern, replacement: newRule.replacement, isRegex: newRule.isRegex)
        }
        showingEditSheet = false
    }

    /// Nhập file: chỉ thêm mẫu chưa có, phân biệt hoa thường (xem `JunkFilterManager.importRules`), xong toast số đếm.
    private func importPickedFile(_ urls: [URL]) {
        guard let url = urls.first else { return }
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: url), let jsonString = String(data: data, encoding: .utf8) else {
            alertMessage = "Không đọc được dữ liệu từ file đã chọn."
            showingAlert = true
            return
        }
        guard let summary = manager.importRules(fromJSONString: jsonString) else {
            alertMessage = "File JSON không đúng định dạng quy tắc lọc rác."
            showingAlert = true
            return
        }
        ToastManager.shared.show(message: summary.message, type: .success)
    }

    private func exportRules() {
        guard let jsonString = manager.exportRulesToJSON() else {
            ToastManager.shared.show(message: "Không có cấu hình để xuất.", type: .error)
            return
        }
        let tempURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("trash_words_config.json")
        do {
            try jsonString.write(to: tempURL, atomically: true, encoding: .utf8)
            self.exportDocumentToShare = ExportDocument(url: tempURL)
        } catch {
            ToastManager.shared.show(message: "Lỗi xuất cấu hình: \(error.localizedDescription)", type: .error)
        }
    }
}
