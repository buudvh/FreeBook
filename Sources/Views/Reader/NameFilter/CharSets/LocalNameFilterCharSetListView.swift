import SwiftUI
import UniformTypeIdentifiers

/// Màn **một bộ chữ của luật lọc** (1.3.1167, anh Bửu: "màn quản lý đủ xóa, nhập xuất, restore về gốc") — đẩy vào
/// `NavigationStack` của màn Lọc name local từ trang "Bộ chữ của luật" (`LocalNameFilterCharSetGroupsView`). Kiểu màn danh
/// sách như "Không phải name": header ‹ + `…` (`.sideDrawerMenu`: Nhập file, Xuất file, Khôi phục mặc định, Xoá hết), ô
/// tìm luôn hiện (chữ Hán / âm Hán-Việt / loại), tiêu đề section "N chữ · đã sửa" + nút "?" giải thích luật, hàng
/// `LocalNameFilterBlocklistRow` (chạm thân hàng mở màn Sửa từ, 🗑), nút `+` nổi mở cùng màn ở chế độ thêm —
/// `LocalNameFilterCharSetEditorSheet`. Bộ **Đuôi dò name** có thêm hàng chip lọc theo loại.
///
/// Store (`LocalNameFilterCharSetStore`) không phát thay đổi ⇒ màn giữ bản chụp ở `@State`, đọc lại sau mọi lần ghi và ở
/// `onAppear`. Sửa có hiệu lực từ lần lọc sau.
struct LocalNameFilterCharSetListView: View {
    typealias ID = LocalNameFilterCharSetID
    typealias Store = LocalNameFilterCharSetStore
    typealias Kind = LocalNameFilter.SuffixKind

    private struct Item: Identifiable {
        /// Mục lưu (đuôi dò: `chữ|loại`).
        let entry: String
        /// Chữ hiện ở hàng.
        let key: String
        let kind: Kind?
        /// Âm Hán-Việt viết thường — cả cho tìm kiếm.
        let reading: String

        var id: String { entry }
        var subtitle: String { kind.map { "\(LocalNameFilterSuffixRow.kindLabel($0)) · \(reading)" } ?? reading }
    }

    /// Đích của màn Sửa từ; `entry == nil` = thêm mới.
    private struct EditorTarget: Identifiable {
        let id = UUID()
        let entry: String?
    }

    let charSet: ID

    @State private var items: [Item] = []
    @State private var isModified = false
    @State private var searchText = ""
    @State private var kindFilter: Kind?
    @State private var editorTarget: EditorTarget?
    @State private var showingMenu = false
    @State private var confirmingRestore = false
    @State private var confirmingClear = false
    @State private var exportedFile: LocalNameFilterListExport.File?
    @State private var showingFilePicker = false

    init(charSet: ID) {
        self.charSet = charSet
    }

    private var isDetection: Bool { charSet.unit == .detectionSuffix }

    private var trimmedQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filteredItems: [Item] {
        var result = items
        if let kindFilter { result = result.filter { $0.kind == kindFilter } }
        let query = trimmedQuery
        guard !query.isEmpty else { return result }
        return result.filter {
            $0.key.contains(query) || $0.reading.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }

    private var sectionTitle: String {
        if !trimmedQuery.isEmpty { return "\(filteredItems.count) kết quả cho \"\(trimmedQuery)\"" }
        let count = LocalNameFilterAffixKindFilterBar.formattedCount(kindFilter == nil ? items.count : filteredItems.count)
        return "\(count) \(charSet.unitNoun)\(isModified ? " · đã sửa" : "")"
    }

    var body: some View {
        VStack(spacing: 0) {
            if isDetection { kindBar }
            list
        }
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Tìm chữ Hán hoặc âm Hán-Việt")
        .backPageTitle(charSet.title)
        .floatingAddButton("Thêm \(charSet.unitNoun)") {
            editorTarget = EditorTarget(entry: nil)
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showingMenu = true
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                        .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Tuỳ chọn bộ \(charSet.title)")
            }
        }
        .sideDrawerMenu(isPresented: $showingMenu, title: charSet.title) {
            SideDrawerActionRow("Nhập file", systemImage: "square.and.arrow.down") {
                showingFilePicker = true
            }
            SideDrawerActionRow("Xuất file", systemImage: "square.and.arrow.up") {
                exportList()
            }
            SideDrawerActionRow("Khôi phục mặc định", systemImage: "arrow.uturn.backward") {
                confirmingRestore = true
            }
            .disabled(!isModified)
            SideDrawerActionRow("Xoá hết", systemImage: "trash", role: .destructive) {
                confirmingClear = true
            }
            .disabled(items.isEmpty)
        }
        .sheet(item: $editorTarget) { target in
            Group {
                LocalNameFilterCharSetEditorSheet(id: charSet, original: target.entry) { entry, replacing in
                    save(entry, replacing: replacing)
                }
            }
            .appGlassSheet()
        }
        .sheet(item: $exportedFile) { file in
            ShareSheet(activityItems: [file.url])
        }
        .dataImportFilePicker(
            isPresented: $showingFilePicker,
            allowedContentTypes: [.plainText, .text],
            title: "Nhập bộ \(charSet.title)"
        ) { url, mode in
            importFile(url, mode: mode)
        }
        .confirmationDialog("Khôi phục bộ \(charSet.title) về bản gốc?", isPresented: $confirmingRestore,
                            titleVisibility: .visible) {
            Button("Khôi phục mặc định", role: .destructive) { restoreDefault() }
            Button("Hủy", role: .cancel) {}
        } message: {
            Text("Bỏ mọi mục đã thêm, sửa hoặc xoá trong bộ này. Có hiệu lực từ lần lọc sau.")
        }
        .confirmationDialog("Xoá hết bộ \(charSet.title)?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Xoá hết \(items.count) \(charSet.unitNoun)", role: .destructive) { removeAll() }
            Button("Hủy", role: .cancel) {}
        } message: {
            Text("Luật dùng bộ này sẽ không bắt được gì. Muốn có lại bản gốc thì chọn Khôi phục mặc định.")
        }
        .onAppear { reload() }
    }

    /// Chip lọc theo loại của bộ đuôi dò (dùng lại kiểu chip của màn Hậu tố).
    private var kindBar: some View {
        let counts = Dictionary(grouping: items, by: { $0.kind }).mapValues(\.count)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                LocalNameFilterAffixKindFilterBar.chip(
                    title: "Tất cả \(LocalNameFilterAffixKindFilterBar.formattedCount(items.count))",
                    isSelected: kindFilter == nil
                ) {
                    kindFilter = nil
                }
                ForEach(Kind.allCases, id: \.self) { kind in
                    let count = counts[kind] ?? 0
                    if count > 0 || kindFilter == kind {
                        LocalNameFilterAffixKindFilterBar.chip(
                            title: "\(LocalNameFilterSuffixRow.kindLabel(kind)) \(LocalNameFilterAffixKindFilterBar.formattedCount(count))",
                            isSelected: kindFilter == kind
                        ) {
                            kindFilter = kind
                        }
                    }
                }
            }
            .padding(.horizontal, HeaderMetrics.horizontalMargin)
            .padding(.vertical, 6)
        }
    }

    private var list: some View {
        List { Group {
            Section {
                let shown = filteredItems
                if shown.isEmpty {
                    Text(verbatim: items.isEmpty ? "Bộ đang trống. Bấm + để thêm, hoặc Khôi phục mặc định ở menu …." : "Không có mục nào khớp.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                ForEach(shown) { item in
                    LocalNameFilterBlocklistRow(
                        term: item.key,
                        subtitle: item.subtitle,
                        onEdit: { editorTarget = EditorTarget(entry: item.entry) },
                        onDelete: { remove(item) }
                    )
                }
            } header: {
                SectionHelpHeader(sectionTitle, paragraphs: helpParagraphs)
            }
        }.glassSheetRows() }
        .listStyle(.plain)
    }

    private var helpParagraphs: [LocalizedStringKey] {
        charSet.help.map { LocalizedStringKey($0) } + [
            "Sửa có hiệu lực **từ lần lọc sau**, cho mọi truyện. **Khôi phục mặc định** (menu …) đưa bộ về bản gốc của app."
        ]
    }

    // MARK: - Thao tác

    private func reload() {
        let phienAm = TranslationManager.shared.phienAmMap
        items = Store.shared.entries(charSet).map { entry in
            let parsed = isDetection ? Store.parseDetectionEntry(entry) : nil
            let key = parsed?.key ?? entry
            return Item(entry: entry, key: key, kind: parsed?.kind, reading: Self.reading(of: key, phienAm: phienAm))
        }
        isModified = Store.shared.isModified(charSet)
    }

    /// Âm Hán-Việt viết thường, mỗi chữ lấy cách đọc đầu (`PhienAmReading`); chữ không có âm giữ nguyên.
    private static func reading(of key: String, phienAm: [String: String]) -> String {
        key.map { PhienAmReading.reading(of: String($0), in: phienAm) }
            .joined(separator: " ")
            .lowercased()
    }

    /// Lưu từ màn Sửa từ: `replacing == nil` ⇒ thêm; khác ⇒ đổi mục đó. `nil` = đã lưu; chuỗi = lỗi để sheet hiện.
    private func save(_ entry: String, replacing original: String?) -> String? {
        if let original, original == entry { return nil }
        let error = original.map { Store.shared.replace($0, with: entry, in: charSet) } ?? Store.shared.add(entry, to: charSet)
        reload()
        if let error { return error }
        let shown = Store.displayKey(entry, in: charSet)
        let message = original.map { "Đã đổi \(Store.displayKey($0, in: charSet)) thành \(shown)" }
            ?? "Đã thêm \(shown) vào \(charSet.title)"
        ToastManager.shared.show(message: message, type: .success)
        return nil
    }

    private func remove(_ item: Item) {
        let error = Store.shared.remove(item.entry, from: charSet)
        reload()
        ToastManager.shared.show(message: error ?? "Đã xoá \(item.key)", type: error == nil ? .success : .error)
    }

    private func removeAll() {
        Store.shared.removeAll(charSet)
        reload()
        ToastManager.shared.show(message: "Đã xoá hết bộ \(charSet.title)", type: .success)
    }

    private func restoreDefault() {
        Store.shared.restoreDefault(charSet)
        reload()
        ToastManager.shared.show(message: "Đã khôi phục bộ \(charSet.title) về bản gốc", type: .success)
    }

    private func exportList() {
        let content = Store.shared.exportContent(charSet)
        do {
            exportedFile = try LocalNameFilterListExport.write(content, fileStem: charSet.fileStem, isBookScope: false)
        } catch {
            AppLogger.shared.log("❌ [LọcName] Không xuất được bộ chữ \(charSet.rawValue): \(error.localizedDescription)")
            ToastManager.shared.show(message: "Không xuất được file: \(error.localizedDescription)", type: .error)
        }
    }

    private func importFile(_ url: URL, mode: DataImportMode) {
        let result = Store.shared.importFile(at: url, mode: mode, into: charSet)
        reload()
        switch result {
        case .success(let outcome):
            ToastManager.shared.show(message: outcome.summary(unit: charSet.unitNoun, countsUpdates: isDetection), type: .success)
        case .failure(let failure):
            AppLogger.shared.log("❌ [LọcName] Không nhập được bộ chữ \(charSet.rawValue): \(failure.message)")
            ToastManager.shared.show(message: "Lỗi nhập bộ \(charSet.title): \(failure.message)", type: .error)
        }
    }
}
