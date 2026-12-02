import SwiftUI
import UniformTypeIdentifiers

struct TOCRulesConfigView: View {
    private struct ExportDocument: Identifiable {
        var id: String { url.absoluteString }
        let url: URL
    }

    @State private var rules: [TOCRule] = []
    @State private var isLoading = false
    @State private var isSaving = false
    @State private var isImporting = false
    @State private var isExporting = false
    @State private var isEditingMode = false
    @State private var activeSaveCount = 0

    // State cho Form Thêm/Sửa
    @State private var showingAddEditSheet = false
    @State private var editingRule: TOCRule? = nil
    @State private var inputName = ""
    @State private var inputRule = ""
    @State private var inputExample = ""
    @State private var inputEnabled = true

    // State cho Nhập/Xuất file JSON
    /// Bộ chọn file của `.dataImportFilePicker`: chọn file trước, popup chọn cách nhập hiện sau (kèm tên file).
    @State private var showingFileImporter = false
    @State private var exportDocumentToShare: ExportDocument? = nil
    @State private var activeExportURL: URL? = nil

    // State cho Khôi phục mặc định & Thao tác
    @State private var showingResetConfirmation = false
    @State private var showingOptionsMenu = false // Ngăn kéo "…"
    @State private var debounceSaveTask: Task<Void, Never>? = nil

    private var defaultIDs: Set<String> {
        Set(TranslateUtils.getDefaultTOCRules().map(\.id))
    }

    var body: some View {
        Group {
            if isLoading && rules.isEmpty {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Đang tải danh sách quy tắc TOC...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            } else if rules.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "list.bullet.rectangle")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary)
                    Text("Chưa có quy tắc TOC nào")
                        .font(.headline)
                        .foregroundColor(.secondary)
                    Text("Nhấn nút + ở góc dưới để thêm, hoặc biểu tượng 3 chấm trên thanh công cụ để khôi phục mặc định.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
            } else {
                List { Group {
                    Section {
                        ForEach(rules) { rule in
                            ruleRow(for: rule)
                                .deleteDisabled(isDefaultRule(rule))
                        }
                        .onDelete(perform: deleteCustomRules)
                        .onMove(perform: moveRules)
                    } header: {
                        SectionHelpHeader("Quy tắc TOC", paragraphs: ["Các quy tắc TOC trên cùng sẽ được kiểm tra trước khi nhận diện tiêu đề chương TXT."])
                    }
                }.glassSheetRows() }
                .environment(\.editMode, isEditingMode ? .constant(.active) : .constant(.inactive))
            }
        }
        // Lấp đầy màn để nút "+" nổi nằm góc dưới phải cả khi đang tải / danh sách rỗng (lúc đó không có `List`).
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .floatingAddButton("Thêm quy tắc") {
            // Cùng điều kiện khoá nút "…" cũ: thêm lúc đang tải/lưu sẽ ghi đè bằng `rules` chưa đủ.
            guard !(isLoading || isSaving || isImporting || isExporting) else { return }
            prepareForAdd()
        }
        .backPageTitle("Quy tắc TOC (Chương TXT)")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: { showingOptionsMenu = true }) {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                        .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Tùy chọn")
                .disabled(isLoading || isSaving || isImporting || isExporting)
            }
        }
        .sideDrawerMenu(isPresented: $showingOptionsMenu, title: "Quy tắc TOC (Chương TXT)") {
            SideDrawerActionRow(
                isEditingMode ? "Hoàn tất sắp xếp" : "Sắp xếp quy tắc",
                systemImage: isEditingMode ? "checkmark.circle" : "arrow.up.arrow.down"
            ) {
                withAnimation { isEditingMode.toggle() }
            }
            SideDrawerDivider()
            SideDrawerActionRow("Nhập cấu hình JSON", systemImage: "square.and.arrow.down", action: prepareForImport)
            SideDrawerActionRow("Xuất cấu hình JSON", systemImage: "square.and.arrow.up", action: exportRules)
            SideDrawerDivider()
            SideDrawerActionRow("Khôi phục mặc định", systemImage: "arrow.counterclockwise", role: .destructive) {
                showingResetConfirmation = true
            }
        }
        .task {
            await loadRules()
        }
        .sheet(isPresented: $showingAddEditSheet) {
            Group {
                addEditSheet
            }
            .appGlassSheet()
        }
        .alert("Khôi Phục Mặc Định", isPresented: $showingResetConfirmation) {
            Button("Hủy", role: .cancel) {}
            Button("Khôi phục", role: .destructive) {
                restoreDefaults()
            }
        } message: {
            Text("Bạn có chắc chắn muốn xóa toàn bộ quy tắc tùy chỉnh và đưa bộ quy tắc TOC về trạng thái gốc xuất xưởng không?")
        }
        .dataImportFilePicker(
            isPresented: $showingFileImporter,
            allowedContentTypes: [.json],
            title: "Nhập quy tắc TOC"
        ) { url, mode in
            handlePickedImportFile(url, mode: mode)
        }
        .sheet(item: $exportDocumentToShare, onDismiss: {
            if let url = activeExportURL {
                try? FileManager.default.removeItem(at: url)
                activeExportURL = nil
            }
        }) { doc in
            ShareSheet(activityItems: [doc.url]) { _, completed, _, error in
                if completed {
                    ToastManager.shared.show(message: "Xuất cấu hình TOC thành công!", type: .success)
                } else if let error = error {
                    ToastManager.shared.show(message: "Lỗi xuất file: \(error.localizedDescription)", type: .error)
                }
                if let url = activeExportURL {
                    try? FileManager.default.removeItem(at: url)
                    activeExportURL = nil
                }
            }
        }
    }

    // MARK: - Add / Edit Sheet
    @ViewBuilder
    private var addEditSheet: some View {
        let trimmedName = inputName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedRule = inputRule.trimmingCharacters(in: .whitespacesAndNewlines)
        let isNameValid = !trimmedName.isEmpty && trimmedName.count <= 100
        let isRuleValid = !trimmedRule.isEmpty && TranslateUtils.validateTOCRulePattern(trimmedRule) == nil

        NavigationStack {
            Form { Group {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        TextField("Tên quy tắc (ví dụ: Quyển x)", text: $inputName)

                        if trimmedName.count > 100 {
                            Text("⚠️ Tên quy tắc không được vượt quá 100 ký tự.")
                                .font(.caption2)
                                .foregroundColor(.red)
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        TextField("Mẫu Regex (Pattern)", text: $inputRule)
                            .font(.system(.body, design: .monospaced))
                            .textInputAutocapitalization(.never)
                        if let err = TranslateUtils.validateTOCRulePattern(inputRule), !trimmedRule.isEmpty {
                            Text("⚠️ \(err)")
                                .font(.caption2)
                                .foregroundColor(.red)
                        }
                    }
                    TextField("Ví dụ mẫu (không bắt buộc)", text: $inputExample)
                    Toggle("Kích hoạt quy tắc", isOn: $inputEnabled)
                } header: {
                    SectionHelpHeader("Thông tin quy tắc TOC", paragraphs: ["Biểu thức chính quy Regex cần phù hợp với định dạng dòng tiêu đề chương trong file TXT."])
                }
            }.glassSheetRows() }
            .pageTitle(editingRule == nil ? "Thêm quy tắc mới" : "Sửa quy tắc")
            // Cao vừa nội dung (1.3.1209, anh Bửu: "sửa luôn tất cả sheet … lần sau mở thẳng theo chiều cao"; trước cố
            // định 340). Lần đầu 320 (tính theo phần tử): tiêu đề 56 · khoảng trên 20 · tiêu đề nhóm 35 · 3 ô nhập + 1
            // công tắc × 44 · vạch home 34 ≈ 321 (dòng báo lỗi đỏ chỉ hiện khi gõ sai ⇒ cuộn). Từ lần sau: số đã nhớ.
            .fittedSheet("Thêm / Sửa quy tắc TOC", fallbackHeight: 320)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        saveRuleFromForm()
                    }
                    .headerTextButton()
                    .disabled(!isNameValid || !isRuleValid)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: - Data Operations & In-Flight Save Tracking
    private func incrementSaveCount() {
        activeSaveCount += 1
        isSaving = true
    }

    private func decrementSaveCount() {
        activeSaveCount = max(0, activeSaveCount - 1)
        if activeSaveCount == 0 {
            isSaving = false
        }
    }

    private func cancelPendingDebounce() {
        debounceSaveTask?.cancel()
        debounceSaveTask = nil
    }

    /// **Không** `private`: `ruleRow` ở `TOCRulesConfigView+Row.swift` gọi (Swift giới hạn `private` theo file).
    func isDefaultRule(_ rule: TOCRule) -> Bool {
        defaultIDs.contains(rule.id)
    }

    private func loadRules() async {
        isLoading = true
        let fetched = await Task.detached(priority: .userInitiated) {
            TranslateUtils.getAllTOCRules()
        }.value
        self.rules = fetched
        self.isLoading = false
    }

    private func reloadRulesFromDisk() async {
        let fetched = await Task.detached(priority: .userInitiated) {
            TranslateUtils.getAllTOCRules()
        }.value
        self.rules = fetched
    }

    private func onRulesChanged(_ newRules: [TOCRule]) {
        self.rules = newRules
        cancelPendingDebounce()

        debounceSaveTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000)
            guard !Task.isCancelled else { return }

            incrementSaveCount()
            let snapshot = newRules

            defer {
                decrementSaveCount()
            }

            let success = await TOCRuleSaveCoordinator.shared.scheduleSave(snapshot)
            guard !Task.isCancelled else { return }

            if !success {
                ToastManager.shared.show(message: "Lỗi: Không thể lưu quy tắc TOC vào ổ đĩa", type: .error)
                await reloadRulesFromDisk()
            }
        }
    }

    private func deleteCustomRules(at offsets: IndexSet) {
        var updated = rules
        let targetIndices = offsets.filter { index in
            guard index < updated.count else { return false }
            return !isDefaultRule(updated[index])
        }
        guard !targetIndices.isEmpty else { return }

        for index in targetIndices.sorted().reversed() {
            updated.remove(at: index)
        }
        onRulesChanged(updated)
    }

    /// Icon Tắt/Bật của hàng — đúng logic `Binding.set` của `Toggle` cũ. Không `private`: gọi từ file `+Row`.
    func setRuleEnabled(_ rule: TOCRule, _ enabled: Bool) {
        var updated = rules
        if let idx = updated.firstIndex(where: { $0.id == rule.id }) {
            updated[idx].enabled = enabled
            onRulesChanged(updated)
        }
    }

    /// Icon Xoá của hàng: xoá theo `id`, đi đúng `deleteCustomRules` (rule mặc định bị bỏ qua). Gọi từ file `+Row`.
    func deleteCustomRule(id: String) {
        guard let index = rules.firstIndex(where: { $0.id == id }) else { return }
        deleteCustomRules(at: IndexSet(integer: index))
    }

    private func moveRules(from source: IndexSet, to destination: Int) {
        var updated = rules
        updated.move(fromOffsets: source, toOffset: destination)
        onRulesChanged(updated)
    }

    private func prepareForAdd() {
        editingRule = nil
        inputName = ""
        inputRule = ""
        inputExample = ""
        inputEnabled = true
        showingAddEditSheet = true
    }

    /// **Không** `private`: `ruleRow` ở file `+Row` gọi.
    func prepareForEdit(_ rule: TOCRule) {
        editingRule = rule
        inputName = rule.name
        inputRule = rule.rule
        inputExample = rule.example ?? ""
        inputEnabled = rule.enabled
        showingAddEditSheet = true
    }

    private func saveRuleFromForm() {
        cancelPendingDebounce()

        let name = inputName.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = inputRule.trimmingCharacters(in: .whitespacesAndNewlines)
        let exampleStr = inputExample.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalExample = exampleStr.isEmpty ? nil : exampleStr

        var updated = rules
        if let editing = editingRule {
            if let idx = updated.firstIndex(where: { $0.id == editing.id }) {
                updated[idx] = TOCRule(
                    id: editing.id,
                    name: name,
                    rule: pattern,
                    example: finalExample,
                    enabled: inputEnabled
                )
            }
        } else {
            let newRule = TOCRule(
                id: UUID().uuidString,
                name: name,
                rule: pattern,
                example: finalExample,
                enabled: inputEnabled
            )
            updated.append(newRule)
        }

        showingAddEditSheet = false
        incrementSaveCount()
        Task { @MainActor in
            defer { decrementSaveCount() }
            let success = await TOCRuleSaveCoordinator.shared.scheduleSave(updated)
            if success {
                self.rules = updated
            } else {
                ToastManager.shared.show(message: "Lỗi: Không thể lưu quy tắc vào ổ đĩa", type: .error)
                await reloadRulesFromDisk()
            }
        }
    }

    private func restoreDefaults() {
        cancelPendingDebounce()

        let defaults = TranslateUtils.getDefaultTOCRules()
        incrementSaveCount()
        Task { @MainActor in
            defer { decrementSaveCount() }
            let success = await TOCRuleSaveCoordinator.shared.scheduleSave(defaults)
            if success {
                self.rules = defaults
                ToastManager.shared.show(message: "Đã khôi phục bộ quy tắc TOC mặc định thành công", type: .success)
            } else {
                ToastManager.shared.show(message: "Lỗi: Không thể khôi phục bộ quy tắc mặc định", type: .error)
                await reloadRulesFromDisk()
            }
        }
    }

    // MARK: - Import & Export Actions
    private func prepareForImport() {
        showingFileImporter = true
    }

    private func handlePickedImportFile(_ url: URL, mode: DataImportMode) {
        isImporting = true
        Task { @MainActor in
            defer { self.isImporting = false }
            let result = await Task.detached(priority: .userInitiated) { () -> Result<[TOCRule], TOCRuleImportError> in
                let accessing = url.startAccessingSecurityScopedResource()
                defer {
                    if accessing {
                        url.stopAccessingSecurityScopedResource()
                    }
                }

                let resourceValues = try? url.resourceValues(forKeys: [.fileSizeKey])
                if let fileSize = resourceValues?.fileSize, fileSize > 500 * 1024 {
                    return .failure(.fileTooLarge(maxKB: 500))
                }

                guard let data = try? Data(contentsOf: url) else {
                    return .failure(.custom("Không thể đọc dữ liệu từ file đã chọn."))
                }
                return TranslateUtils.validateImportedTOCRules(data)
            }.value

            switch result {
            case .success(let importedList) where importedList.isEmpty:
                // File `[]`: "Thay thế toàn bộ" sẽ xoá sạch quy tắc (không còn thêm lại mặc định) ⇒ chặn như file rỗng.
                ToastManager.shared.show(message: "File không có quy tắc mục lục nào — không nhập.", type: .error)
            case .success(let importedList):
                applyImport(importedList, mode: mode)
            case .failure(let error):
                ToastManager.shared.show(message: "Lỗi nhập file JSON: \(error.localizedDescription)", type: .error)
            }
        }
    }

    /// Áp theo chế độ đã chọn ở popup (khoá = `id`, xem `TOCRuleImporter`), lưu xong toast số đếm.
    private func applyImport(_ imported: [TOCRule], mode: DataImportMode) {
        cancelPendingDebounce()

        let outcome = TOCRuleImporter.apply(imported, to: rules, mode: mode)
        let newRules = outcome.rules
        incrementSaveCount()
        Task { @MainActor in
            defer { decrementSaveCount() }
            let success = await TOCRuleSaveCoordinator.shared.scheduleSave(newRules)
            if success {
                self.rules = newRules
                ToastManager.shared.show(message: outcome.summary.message, type: .success)
            } else {
                ToastManager.shared.show(message: "Lỗi: Không thể lưu dữ liệu nhập vào ổ đĩa", type: .error)
                await reloadRulesFromDisk()
            }
        }
    }

    private func exportRules() {
        cancelPendingDebounce()

        isExporting = true
        let snapshot = rules
        Task { @MainActor in
            defer { isExporting = false }
            let saveOK = await TOCRuleSaveCoordinator.shared.scheduleSave(snapshot)
            await TOCRuleSaveCoordinator.shared.flush()

            if !saveOK {
                ToastManager.shared.show(message: "Lỗi: Không thể lưu bản ghi trước khi xuất file", type: .error)
                return
            }

            guard let jsonData = try? JSONEncoder().encode(snapshot) else {
                ToastManager.shared.show(message: "Lỗi mã hóa dữ liệu quy tắc TOC", type: .error)
                return
            }

            let fileName = "toc_rules_config_\(UUID().uuidString.prefix(8)).json"
            let tempURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(fileName)

            do {
                try jsonData.write(to: tempURL, options: .atomic)
                self.activeExportURL = tempURL
                self.exportDocumentToShare = ExportDocument(url: tempURL)
            } catch {
                ToastManager.shared.show(message: "Lỗi tạo file xuất: \(error.localizedDescription)", type: .error)
            }
        }
    }
}
