import SwiftUI

/// Danh sách rule của **một phạm vi** (bộ chung, bộ tên chương hoặc bộ riêng của truyện), có **2 tab**
/// Đang bật / Đã tắt, ô tìm kiếm và hàng pill "Thử rule" ở đầu (sheet thử áp đúng bộ đang xem).
///
/// Các đường vào cùng dùng view này, chỉ khác `scope`: hub Từ điển của Reader (Rule Riêng / Tên chương /
/// Chung) và mục Công cụ của màn Quản lý rule dịch (bộ chung, bộ tên chương).
///
/// Bẫy layout phải giữ: mỗi rule là **một hàng `List` thật**. Không bọc `LazyVStack`/`LazyHStack`
/// trong một hàng — `List` của iOS 16+ chạy trên `UICollectionView` + compositional layout, lazy
/// container bên trong cell làm layout tự vô hiệu giữa lượt cập nhật cell và trap `EXC_BREAKPOINT`
/// (đã crash thật ở 1.3.269). Chặn danh sách dài bằng cách **cắt dữ liệu** (`prefix`).
///
/// Bẫy thứ hai: identity của `ForEach` là **mẫu rule** sau khi file đã canonical first-wins, không
/// phải `sourceLine` — số dòng đổi sau mỗi lần thêm/xoá và dùng nó làm identity chính là nguyên nhân
/// crash ở 1.3.271.
struct QuickTranslationRuleListView: View {
    let scope: QuickTranslationRuleScope
    /// Lỗi trạng thái runtime do màn quản lý tính (`DICT_TOKEN_WITHOUT_DICTIONARY`) — không nằm trong
    /// snapshot nên phải truyền vào để badge của hàng nói đủ.
    let extraIssues: [QuickTranslationRuleIssue]
    /// bookId của màn đang mở, chỉ dùng khi phạm vi không thuộc truyện nào (chung / tên chương) để biết
    /// đích "riêng" của nút Chuyển.
    let contextBookId: String?

    @ObservedObject private var store = QuickTranslationRuleStore.shared
    @ObservedObject private var bookStore = QuickTranslationRuleBookStore.shared
    @ObservedObject private var chapterStore = QuickTranslationRuleChapterStore.shared
    @ObservedObject private var disableStore = QuickTranslationRuleDisableStore.shared

    @State private var searchText = ""
    @State private var visibleLimit = pageSize
    @State private var editorMode: QuickTranslationRuleEditorSheet.Mode? = nil
    @State private var showingDisabled = false
    @State private var shareSourceRule: DisplayRule? = nil
    /// Chia sẻ **cả bộ** rule riêng, mở từ menu `ellipsis.circle` — nơi chứa mọi thao tác cả-bộ.
    @State private var showingShareAll = false
    /// Sheet "Thử rule" (pill đầu danh sách) — áp đúng bộ đang xem (`QuickTranslationRuleTesterSheet`).
    @State private var showingTester = false

    private static let pageSize = 200
    /// Cuộn vô cực: nạp trang kế khi còn chừng này hàng nữa tới cuối.
    private static let prefetchDistance = 50

    private struct DisplayRule: Identifiable {
        let rule: QuickTranslationCompiledRule

        var id: String { rule.pattern }
    }

    init(
        scope: QuickTranslationRuleScope = .global,
        extraIssues: [QuickTranslationRuleIssue] = [],
        contextBookId: String? = nil
    ) {
        self.scope = scope
        self.extraIssues = extraIssues
        self.contextBookId = contextBookId
    }

    // MARK: - Dữ liệu

    private var snapshot: QuickTranslationRuleSnapshot? {
        switch scope {
        case .global: return store.currentSnapshot
        case .chapterTitle: return chapterStore.currentSnapshot
        case .book(let bookId): return bookStore.snapshot(for: bookId)
        }
    }

    /// Tiêu đề trang theo phạm vi.
    private var pageTitle: String {
        switch scope {
        case .global: return "Rule chung"
        case .chapterTitle: return "Rule tên chương"
        case .book: return "Rule riêng truyện"
        }
    }

    /// Chữ hiện khi phạm vi chưa có rule nào.
    private var emptyMessage: String {
        switch scope {
        case .global:
            return "Chưa có bộ rule nào. Tải bộ mặc định ở màn Quản lý rule dịch, nhập file ở menu …, hoặc bấm + để tự thêm rule đầu tiên."
        case .chapterTitle:
            return "Chưa có rule tên chương. Bấm + để thêm, hoặc dùng nút Chuyển ở danh sách rule chung / rule riêng."
        case .book:
            return "Truyện này chưa có rule riêng. Bấm + để thêm, hoặc dùng nút Chuyển ở danh sách rule chung."
        }
    }

    private var ruleRows: [DisplayRule] {
        guard let snapshot else { return [] }
        return snapshot.rules.map { DisplayRule(rule: $0) }
    }

    private var disabledPatterns: Set<String> {
        Set(disableStore.disabledPatterns(for: scope))
    }

    /// Chỉ hàng của bộ **riêng** mới báo "tắt ở bộ chung"; bộ tên chương có file tắt của chính nó.
    private var globallyDisabledPatterns: Set<String> {
        scope.bookId == nil ? [] : Set(disableStore.disabledPatterns(for: .global))
    }

    private func isDisabled(_ rule: QuickTranslationCompiledRule) -> Bool {
        disabledPatterns.contains(rule.pattern)
    }

    /// Gộp cảnh báo theo dòng để hàng nào có vấn đề thì thấy ngay, không phải mở sheet đối chiếu.
    private var issuesByLine: [Int: [QuickTranslationRuleIssue]] {
        let snapshotIssues = snapshot?.issues ?? []
        return Dictionary(grouping: snapshotIssues + extraIssues, by: { $0.sourceLine })
    }

    /// Tab quyết định tập hàng; tìm kiếm lọc **trong** tab đang mở.
    private var tabRows: [DisplayRule] {
        let disabled = disabledPatterns
        return ruleRows.filter { disabled.contains($0.rule.pattern) == showingDisabled }
    }

    /// Tìm theo mẫu, theo bản dịch, **và** theo số dòng — số dòng là thứ sheet lỗi in ra, nên đó là
    /// đường tự nhiên nhất để đi từ một cảnh báo tới rule tương ứng.
    private var filteredRows: [DisplayRule] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return tabRows }
        let line = Int(query)
        return tabRows.filter {
            (line != nil && $0.rule.sourceLine == line)
                || $0.rule.pattern.localizedCaseInsensitiveContains(query)
                || $0.rule.replacement.localizedCaseInsensitiveContains(query)
        }
    }

    private var enabledCount: Int {
        let disabled = disabledPatterns
        return ruleRows.filter { !disabled.contains($0.rule.pattern) }.count
    }

    private var disabledCount: Int {
        ruleRows.count - enabledCount
    }

    var body: some View {
        List { Group {
            Section { QuickTranslationRuleTesterPill { showingTester = true }.listRowSeparator(.hidden) }
            tabSection
            rulesSection
        }.glassSheetRows() }
        .listStyle(.plain)
        // Nút "+" nổi thay nút "+" trên header — header chỉ còn nút quay lại và "…" (`quickTranslationRuleIOMenu`).
        .floatingAddButton("Thêm rule") {
            editorMode = .add(prefilledPattern: "", prefilledReplacement: "")
        }
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Tìm mẫu, bản dịch hoặc số dòng...")
        .backPageTitle(pageTitle)
        .quickTranslationRuleIOMenu(
            scope: scope,
            showingDisabled: showingDisabled,
            onShareAll: scope.bookId == nil ? nil : { showingShareAll = true }
        ) {
            visibleLimit = Self.pageSize
        }
        .sheet(item: $editorMode) { mode in
            Group {
                // Nút + lưu đúng phạm vi đang mở: bộ riêng có truyện ⇒ menu Lưu; chung / tên chương ⇒ chạm Lưu là lưu
                // thẳng vào bộ đang xem (`defaultScope`), nhấn giữ để chọn bộ khác.
                QuickTranslationRuleEditorSheet(
                    mode: mode,
                    defaultScope: scope,
                    contextBookId: scope.bookId
                ) { pattern, replacement, targetScope, replacing in
                    let result = await QuickTranslationRuleMutation.shared.perform(
                        .upsert(oldPattern: replacing, pattern: pattern, replacement: replacement, scope: targetScope))
                    report(result, successMessage: "Đã lưu rule.")
                    return result
                }
            }
            .appGlassSheet()
        }
        .sheet(item: $shareSourceRule) { _ in
            Group {
                shareSheetContent
            }
            .appGlassSheet()
        }
        .sheet(isPresented: $showingShareAll) {
            Group {
                shareSheetContent
            }
            .appGlassSheet()
        }
        .sheet(isPresented: $showingTester) {
            Group { QuickTranslationRuleTesterSheet(scope: scope, contextBookId: contextBookId) }.appGlassSheet()
        }
        .onChange(of: searchText) { _, _ in
            visibleLimit = Self.pageSize
        }
        .onChange(of: showingDisabled) { _, _ in
            visibleLimit = Self.pageSize
        }
    }

    /// Chia sẻ **cả bộ rule riêng** sang truyện khác, dùng lại đúng sheet chọn truyện của từ điển.
    /// Chế độ chọn ở popup 3 cách nhập của sheet (thay toàn bộ / gộp — trùng mẫu lấy mới / chỉ thêm mẫu mới); rule đang
    /// tắt ở truyện nguồn không được chia sẻ (`QuickTranslationRuleExporter`).
    @ViewBuilder
    private var shareSheetContent: some View {
        if case .book(let bookId) = scope {
            BookShareTargetSheet(excludedBookId: bookId) { target, mode in
                let preview = QuickTranslationRuleTransfer.shareCounts(from: bookId, to: target.bookId, mode: mode)
                let outcome = QuickTranslationRuleTransfer.shareBookRules(
                    from: bookId,
                    to: target.bookId,
                    mode: mode
                )
                let counts = mode == .replaceAll ? "thay toàn bộ"
                    : "thêm \(preview.added), cập nhật \(preview.updated)"
                report(outcome, successMessage: "Đã chia sẻ bộ rule riêng sang \"\(target.title)\" (\(counts)).")
            }
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Tab + tóm tắt

    @ViewBuilder
    private var tabSection: some View {
        Section {
            Picker("", selection: $showingDisabled) {
                Text("Đang bật (\(enabledCount))").tag(false)
                Text("Đã tắt (\(disabledCount))").tag(true)
            }
            .pickerStyle(.segmented)

            HStack {
                Text(searchText.isEmpty
                     ? "\(tabRows.count) rule trong tab này"
                     : "\(filteredRows.count)/\(tabRows.count) rule khớp truy vấn")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                Spacer()
            }
        } header: {
            // Hai literal riêng chứ không phải một ternary: SwiftUI chỉ parse markdown cho
            // **chuỗi literal**, ternary trả về `String` nên `**…**` sẽ hiện nguyên dấu sao.
            if scope.isGlobal {
                SectionHelpHeader("Phạm vi rule", paragraphs: ["Tắt ở đây là tắt cho **mọi** truyện. Muốn dùng lại rule đó ở một truyện thì thêm mẫu vào bộ rule riêng của truyện."])
            } else if scope.isChapterTitle {
                SectionHelpHeader("Phạm vi rule", paragraphs: ["Bộ tên chương dùng cho **mọi** truyện nhưng **chỉ** áp khi dịch tên chương, không đụng nội dung chương. Khi trùng mọi tiêu chí ưu tiên khác: bộ riêng của truyện thắng bộ tên chương, bộ tên chương thắng bộ chung. Tắt ở đây là tắt cho mọi truyện."])
            } else {
                SectionHelpHeader("Phạm vi rule", paragraphs: ["Bộ riêng chỉ áp cho truyện này và **thắng** bộ chung khi trùng mọi tiêu chí ưu tiên khác."])
            }
        }
    }

    // MARK: - Danh sách

    @ViewBuilder
    private var rulesSection: some View {
        // Tính MỘT lần mỗi lượt vẽ (lọc + đảo chiều là O(n)); `onAppear` của hàng chỉ so id với mốc tính sẵn.
        let filtered = filteredRows
        let rows = Array(filtered.reversed().prefix(visibleLimit))
        let hasMore = rows.count < filtered.count
        let prefetchId: DisplayRule.ID? = rows.isEmpty ? nil : rows[max(0, rows.count - Self.prefetchDistance)].id
        let lastId = rows.last?.id
        let nextLimit = rows.count + Self.pageSize
        Section {
            if ruleRows.isEmpty {
                Text(emptyMessage)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            } else if rows.isEmpty {
                Text(searchText.isEmpty
                     ? (showingDisabled ? "Chưa tắt rule nào ở phạm vi này." : "Mọi rule ở phạm vi này đang bị tắt.")
                     : "Không có rule nào khớp \"\(searchText)\".")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            ForEach(rows) { row in
                ruleRow(row)
                    .onAppear {
                        // Cuộn vô cực: còn ~50 hàng nữa tới cuối thì nạp trang kế; hàng cuối là lưới an toàn khi cuộn nhanh.
                        // `max` + đích tính sẵn ⇒ hai hàng cùng hiện trong một lượt chỉ nạp thêm một trang.
                        if hasMore && (row.id == prefetchId || row.id == lastId) {
                            visibleLimit = max(visibleLimit, nextLimit)
                        }
                    }
            }
        }
    }

    @ViewBuilder
    private func ruleRow(_ row: DisplayRule) -> some View {
        QuickTranslationRuleEntryRow(
            rule: row.rule,
            scope: scope,
            isDisabled: isDisabled(row.rule),
            isDisabledGlobally: globallyDisabledPatterns.contains(row.rule.pattern),
            issues: issuesByLine[row.rule.sourceLine] ?? [],
            contextBookId: scope.bookId ?? contextBookId,
            onEdit: {
                editorMode = .edit(
                    pattern: row.rule.pattern,
                    replacement: row.rule.replacement,
                    sourceLine: row.rule.sourceLine,
                    scope: scope
                )
            },
            onTransfer: { target in transfer(row.rule, to: target) },
            onShareToBook: { shareSourceRule = row },
            onToggleDisabled: { toggleDisabled(row.rule) },
            onDelete: { delete(row) },
            onMissingContext: {
                ToastManager.shared.show(
                    message: "Không xác định được truyện đang mở nên chưa chuyển được rule sang bộ riêng.",
                    type: .info
                )
            }
        )
    }

    // MARK: - Thao tác

    private func transfer(_ rule: QuickTranslationCompiledRule, to target: QuickTranslationRuleScope) {
        let outcome = QuickTranslationRuleTransfer.copy(
            pattern: rule.pattern,
            replacement: rule.replacement,
            to: target
        )
        // Là COPY: rule ở phạm vi đang xem **vẫn còn**, đúng như nút Chuyển của từ điển.
        report(outcome, successMessage: "Đã chuyển bản sao rule sang \(target.longLabel.lowercased()).")
    }

    private func toggleDisabled(_ rule: QuickTranslationCompiledRule) {
        let disabled = isDisabled(rule)
        let outcome = QuickTranslationRuleDisableStore.shared.setDisabled(
            !disabled,
            pattern: rule.pattern,
            scope: scope
        )
        switch outcome {
        case .success:
            let verb = disabled ? "Đã bật lại" : "Đã tắt"
            let target = scope.bookId == nil ? "cho mọi truyện" : "cho truyện này"
            ToastManager.shared.show(message: "\(verb) rule \(target).", type: .info)
        case .failure(let message):
            ToastManager.shared.show(message: message, type: .error)
        }
    }

    private func delete(_ row: DisplayRule) {
        let outcome: QuickTranslationRuleStore.LoadOutcome
        switch scope {
        case .global:
            outcome = QuickTranslationRuleStore.shared.deleteRule(pattern: row.rule.pattern)
        case .chapterTitle:
            outcome = QuickTranslationRuleChapterStore.shared.deleteRule(pattern: row.rule.pattern)
        case .book(let bookId):
            outcome = QuickTranslationRuleBookStore.shared.deleteRule(pattern: row.rule.pattern, bookId: bookId)
        }
        switch outcome {
        case .success(let ruleCount, _):
            ToastManager.shared.show(message: "Đã xoá rule. Còn \(ruleCount) rule.", type: .info)
        case .rejected(let issues):
            ToastManager.shared.show(
                message: "Không xoá được: file còn \(issues.count) dòng lỗi nặng.",
                type: .error
            )
        case .failure(let message):
            ToastManager.shared.show(message: message, type: .error)
        }
    }

    private func report(
        _ outcome: QuickTranslationRuleStore.LoadOutcome,
        successMessage: String
    ) {
        switch outcome {
        case .success:
            ToastManager.shared.show(message: successMessage, type: .success)
        case .rejected(let issues):
            // Chỉ lưu một rule mới trả `.rejected` (`QuickTranslationRuleMutation`) — số dòng của lỗi không phải dòng file.
            let detail = issues.first.map { "\($0.code.rawValue): \($0.message)" } ?? "lỗi nặng"
            ToastManager.shared.show(message: "Rule không hợp lệ, chưa lưu — \(detail)", type: .error)
        case .failure(let message):
            ToastManager.shared.show(message: message, type: .error)
        }
    }
}
