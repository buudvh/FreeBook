import SwiftUI

/// Sheet thêm / sửa **một** rule dịch, cho **cả ba** phạm vi (bộ chung, bộ tên chương và bộ riêng của truyện).
///
/// Sheet **không** tự đóng khi lưu thất bại: `importRules` validate toàn bộ file, nên một mẫu viết
/// sai (lệch ngoặc, `{2}` vượt số token, không có literal làm neo…) sẽ bị từ chối kèm lý do — đóng
/// sheet lúc đó là bắt người dùng gõ lại từ đầu. Đóng chỉ khi ghi file thành công.
///
/// Phạm vi chọn **lúc bấm Lưu**: ở chế độ **thêm**, nút "Lưu" (hàng cuối) mở **popup giữa màn** ba bộ — riêng truyện
/// (mờ khi không biết truyện) / rule tên chương / chung —, chọn sẵn `defaultScope` (1.3.1210, anh Bửu: "bấm lưu sẽ hiện
/// option lưu", "hiển thị kiểu popup như nhập file"; trước là `Menu` ở header, thêm mà không có truyện thì chạm Lưu lưu
/// thẳng). Ở chế độ sửa, Lưu giữ phạm vi của rule đang sửa — đổi phạm vi lúc sửa là *copy sang bộ khác*, không phải sửa —
/// việc đó đã có nút Chuyển ở danh sách. Sửa mà **đổi mẫu** (1.3.705) thì popup hai mục: "Thay rule cũ" (mẫu mới nằm đúng
/// dòng cũ, mẫu cũ mất) / "Lưu thêm rule mới" (giữ rule cũ). Mẫu không đổi thì chỉ có một kết quả (file khoá theo mẫu,
/// không giữ được hai dòng cùng mẫu) nên Lưu ghi thẳng, đè bản dịch tại chỗ.
///
/// Sheet mở toàn màn (không có nấc nửa màn — đã thử ở 1.3.613, bỏ ở 1.3.615 theo yêu cầu người dùng). Thân là các thẻ kiểu
/// panel Dịch (`+Cards`, 1.3.1210) trong `ScrollView` — `NavigationStack` giữ lại cho trang Hướng dẫn và các trang quản lý
/// token của bảng token.
///
/// Không có nút Hủy (1.3.641): đóng bằng vuốt xuống / chạm ra ngoài — đóng thẳng, **không hỏi** "Bỏ thay đổi?" nữa
/// (1.3.1214, anh Bửu: "bỏ đi việc hỏi lại khi đang sửa lở dở mà đóng"); lượt đóng đó xoá bản nháp (`onUserDismissSheet`) —
/// lối duy nhất xoá nháp ngoài lưu thành công. Vẫn không xoá nháp ở `onDisappear` (SwiftUI dựng lại sheet giữa chừng).
///
/// **Chữ đang gõ không còn chỉ sống trong `@State` của sheet**: nó được mirror sang
/// `QuickTranslationRuleDraftStore` và `init` khôi phục lại từ đó. Lý do đầy đủ ở doc của store — tóm
/// lại là Reader tự chuyển chương lúc đang nghe làm SwiftUI dựng lại content của sheet (sheet vẫn mở),
/// `init` chạy lại và mọi ô về giá trị seed.
///
/// Bốn công cụ nhập nhanh của vế trái đều tác động lên **cùng** một vùng chọn
/// (`selectionStart`/`selectionLength`, tính theo chỉ số ký tự của `Array(pattern)`): ô nhập
/// `QuickTranslationRulePatternField` cấp con trỏ **thật**, dải chip cho chọn token và đặt con trỏ giữa
/// hai chip, bảng token chèn hoặc thay token tại con trỏ, thanh min–max sửa token đang chọn.
///
/// Từ 1.3.336 vế phải có **đúng cơ chế đó**: ô Bản dịch cũng là `QuickTranslationRulePatternField`
/// (khác font) với cặp `replacementSelectionStart`/`replacementSelectionLength` riêng, nên chip `{i}`
/// chèn tại con trỏ thay vì nối vào cuối chuỗi.
///
/// Từ 1.3.556 cả hai ô còn có **hàng gợi ý token trên bàn phím** (`QuickTranslationRuleKeyboardSuggestions`). Chip ở đó
/// chèn qua `UITextInput` như gõ phím, nên chữ và vùng chọn về lại các `@State` trên bằng đúng đường của ô nhập.
struct QuickTranslationRuleEditorSheet: View {
    /// `Identifiable` để màn danh sách mở sheet bằng `.sheet(item:)` — mở theo *dữ liệu* thì không có
    /// khoảng thời gian sheet đã hiện mà state còn rỗng như cách `isPresented` + biến phụ.
    enum Mode: Identifiable {
        /// `prefilledPattern` khác rỗng khi mở từ panel Dịch: mẫu điền sẵn bằng cụm đang chọn.
        ///
        /// `prefilledReplacement` là **nghĩa đang có trong ô nhập nghĩa của panel Dịch** (`customMeaning`),
        /// kể cả nghĩa người dùng vừa sửa tay — mở nút `+` từ đó thì hai ô đã có sẵn cặp mẫu/nghĩa,
        /// không phải gõ lại. Rỗng khi mở từ màn danh sách rule.
        ///
        /// Không dùng giá trị mặc định cho tham số vì Swift không cho phép default argument trong
        /// khai báo case của enum — mọi call site truyền tường minh.
        case add(prefilledPattern: String, prefilledReplacement: String)
        /// Sửa rule đang có. `pattern` là **key** dùng để định vị dòng trong file.
        case edit(pattern: String, replacement: String, sourceLine: Int, scope: QuickTranslationRuleScope)

        /// Bản nháp lưu theo `id` này, nên `id` phải mang **cả** hai giá trị điền sẵn: đổi nghĩa ở panel
        /// Dịch rồi bấm `+` là một điểm khởi đầu khác, không được khôi phục nháp của lần trước.
        var id: String {
            switch self {
            case .add(let prefilled, let replacement): return "add:\(prefilled)|\(replacement)"
            case .edit(let pattern, _, let sourceLine, let scope): return "edit:\(scope.identityKey)#\(sourceLine):\(pattern)"
            }
        }
    }

    let mode: Mode
    /// Phạm vi mặc định khi mở sheet (chỉ dùng ở chế độ thêm). Ở chế độ sửa, phạm vi lấy từ `mode`.
    let defaultScope: QuickTranslationRuleScope
    /// `nil` = không biết truyện nào đang mở ⇒ không có mục "bộ riêng", chỉ lưu được vào bộ chung / tên chương.
    let contextBookId: String?
    /// Trả về kết quả để sheet biết đóng hay giữ; phía gọi chịu trách nhiệm phát toast. `replacing` = mẫu của rule bị
    /// **thay chỗ** (sửa: "Thay rule cũ" hoặc mẫu không đổi); `nil` = thêm / "Lưu thêm rule mới" (giữ rule cũ).
    let onSubmit: (
        _ pattern: String,
        _ replacement: String,
        _ scope: QuickTranslationRuleScope,
        _ replacing: String?
    ) async -> QuickTranslationRuleStore.LoadOutcome

    @Environment(\.dismiss) private var dismiss

    /// `internal` (không `private`): `QuickTranslationRuleEditorSheet+Editing` nằm ở file khác, mà
    /// `private` trong Swift là phạm vi **file** nên extension ngoài file sẽ không thấy được.
    @State var pattern: String
    @State var replacement: String
    @State private var saveScope: QuickTranslationRuleScope
    /// Con trỏ / vùng chọn trong mẫu, đếm theo **ký tự** trên `Array(pattern)`. Nguồn cấp là ô nhập
    /// (`QuickTranslationRulePatternField` báo lên con trỏ thật); dải chip ghi vào đây thì ô nhập nhận
    /// lại — hai chiều cùng một biến, không có bản sao thứ hai.
    @State var selectionStart: Int
    @State var selectionLength: Int
    /// Con trỏ / vùng chọn trong ô **Bản dịch**, cùng đơn vị và cùng lý do `internal` như trên. Có từ
    /// 1.3.336: trước đó chip `{i}` nối thẳng vào **cuối** `replacement` vì ô này là `TextField` và
    /// SwiftUI iOS 17 không cấp vùng chọn của nó.
    @State var replacementSelectionStart: Int
    @State var replacementSelectionLength: Int
    /// Lỗi do store trả về lúc lưu (khác với lỗi cú pháp mà bản nháp tự chấm được).
    @State private var errorText: String? = nil
    @State private var isSaving = false
    /// Ô đang gõ, chỉ để ghi vào bản nháp. Cả hai ô nhập đều là `UIViewRepresentable` nên không dùng
    /// được `@FocusState`; mỗi ô tự báo lên qua `onFocusChange`.
    @State var focusedField: QuickTranslationRuleDraftStore.Field?
    /// Menu nhấn giữ / chip `+` của bảng token (1.3.1063): `internal` vì bảng token dựng ở `+Editing`.
    @State var tokenPalette = QuickTranslationRuleTokenPaletteModel()
    /// Popup chọn nơi lưu / cách lưu (bấm "Lưu" ở hàng cuối).
    @State private var askingSave = false
    /// Đẩy trang Hướng dẫn viết rule (nút "?" trên header).
    @State private var showingGuide = false

    /// Ô đang gõ lúc bản nháp được lưu. Khôi phục ở `onAppear` để một lượt dựng lại không làm tụt
    /// bàn phím giữa lúc gõ.
    let restoredFocus: QuickTranslationRuleDraftStore.Field?
    /// Đúng khi `init` này chạy trên một identity mới mà store đã có bản nháp — tức SwiftUI vừa dựng
    /// lại content của sheet. Log ở `onAppear` (không log trong `init`: `init` chạy lại theo **mỗi**
    /// lượt body của view chủ, còn `onAppear` chỉ nổ một lần cho mỗi identity).
    private let didRestoreDraft: Bool

    init(
        mode: Mode,
        defaultScope: QuickTranslationRuleScope = .global,
        contextBookId: String? = nil,
        onSubmit: @escaping (
            _ pattern: String,
            _ replacement: String,
            _ scope: QuickTranslationRuleScope,
            _ replacing: String?
        ) async -> QuickTranslationRuleStore.LoadOutcome
    ) {
        self.mode = mode
        self.defaultScope = defaultScope
        self.contextBookId = contextBookId
        self.onSubmit = onSubmit

        let seedPattern: String
        let seedReplacement: String
        switch mode {
        case .add(let prefilled, let prefilledReplacement):
            seedPattern = prefilled
            seedReplacement = prefilledReplacement
        case .edit(let pattern, let replacement, _, _):
            seedPattern = pattern
            seedReplacement = replacement
        }

        let restored = QuickTranslationRuleDraftStore.shared.draft(for: mode.id)
        _pattern = State(initialValue: restored?.pattern ?? seedPattern)
        _replacement = State(initialValue: restored?.replacement ?? seedReplacement)
        _saveScope = State(initialValue: restored?.saveScope ?? defaultScope)
        _selectionStart = State(initialValue: restored?.selectionStart ?? Array(seedPattern).count)
        _selectionLength = State(initialValue: restored?.selectionLength ?? 0)
        _replacementSelectionStart = State(
            initialValue: restored?.replacementSelectionStart ?? Array(seedReplacement).count
        )
        _replacementSelectionLength = State(initialValue: restored?.replacementSelectionLength ?? 0)
        restoredFocus = restored?.focus
        didRestoreDraft = restored != nil
    }

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    /// Phạm vi của lần chạm Lưu: chế độ sửa dùng scope từ `mode`; chế độ thêm dùng phạm vi đang chọn
    /// (`defaultScope` lúc mở). Phạm vi riêng mà không biết truyện nào thì về bộ chung như trước.
    private var effectiveScope: QuickTranslationRuleScope {
        if case .edit(_, _, _, let scope) = mode { return scope }
        guard case .book = saveScope else { return saveScope }
        guard let contextBookId, !contextBookId.isEmpty else { return .global }
        return .book(contextBookId)
    }

    /// Giá trị điền sẵn của hai ô, suy từ `mode` (không lưu thành state riêng).
    private var seed: (pattern: String, replacement: String) {
        switch mode {
        case .add(let prefilled, let prefilledReplacement): return (prefilled, prefilledReplacement)
        case .edit(let pattern, let replacement, _, _): return (pattern, replacement)
        }
    }

    private var canSave: Bool {
        !pattern.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var currentDraft: QuickTranslationRuleDraftStore.Draft {
        QuickTranslationRuleDraftStore.Draft(
            pattern: pattern,
            replacement: replacement,
            saveScope: saveScope,
            selectionStart: selectionStart,
            selectionLength: selectionLength,
            replacementSelectionStart: replacementSelectionStart,
            replacementSelectionLength: replacementSelectionLength,
            focus: focusedField
        )
    }

    var body: some View {
        let segments = QuickTranslationRuleDraftAnalyzer.segments(of: pattern)
        let analysis = QuickTranslationRuleDraftAnalyzer.analyze(pattern: pattern, replacement: replacement)

        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    patternCard(segments: segments)
                    replacementCard(analysis: analysis)
                    issuesCard(analysis: analysis, storeError: errorText)
                }
                .padding(.horizontal, HeaderMetrics.horizontalMargin)
                .padding(.top, 4)
                .padding(.bottom, 16)
            }
            .pageTitle(isEditing ? "Sửa rule" : "Thêm rule")
            .tokenPaletteManagement(tokenPalette)
            // Header chỉ còn "?" (mở Hướng dẫn) + tiêu đề + chữ "Lưu" góc phải (1.3.1215, anh Bửu chọn kiểu C ở mockup —
            // "3 nút liên tiếp nhìn hơi xấu"); ⧉ chép mẫu dời vào thẻ Mẫu.
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showingGuide = true } label: {
                        Image(systemName: "questionmark.circle")
                            .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                            .foregroundColor(.secondary)
                            .frame(width: HeaderButtonMetrics.pairIconWidth, height: 36)
                    }
                    .accessibilityLabel("Hướng dẫn viết rule")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Lưu", action: handleSaveTap)
                        .headerTextButton()
                        .disabled(!canSave || isSaving)
                }
            }
            .navigationDestination(isPresented: $showingGuide) { QuickTranslationRuleGuideView() }
            .onAppear {
                if didRestoreDraft {
                    // Không log nội dung mẫu: đây là dữ liệu của người dùng, chỉ cần biết *đã* có một
                    // lượt dựng lại để lần sau chẩn đoán được nguyên nhân gốc.
                    AppLogger.shared.log("📝 [RuleEditor] Sheet dựng lại giữa lúc gõ — đã khôi phục bản nháp (\(isEditing ? "sửa" : "thêm"))")
                }
            }
            .onChange(of: currentDraft) { _, newValue in
                QuickTranslationRuleDraftStore.shared.store(newValue, for: mode.id)
            }
            .onChange(of: pattern) { _, newValue in
                reconcileSelection(after: newValue)
            }
            .onChange(of: replacement) { _, newValue in
                reconcileReplacementSelection(after: newValue)
            }
        }
        .saveChoicePopup(
            isPresented: $askingSave,
            title: isEditing ? "Lưu rule đã đổi mẫu" : "Lưu rule vào bộ",
            message: "\(pattern.trimmed) ⇒ \(replacement)",
            choices: saveChoices,
            initialID: initialSaveChoiceID,
            onConfirm: handleSaveChoice
        )
        // Người dùng tự đóng (vuốt / chạm ngoài) ⇒ bỏ bản nháp — không hỏi "Bỏ thay đổi?" nữa (1.3.1214).
        .onUserDismissSheet {
            QuickTranslationRuleDraftStore.shared.clear(id: mode.id)
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: - Lưu

    /// Sửa mà mẫu không đổi ⇒ ghi thẳng (đè bản dịch tại chỗ); mọi trường hợp khác ⇒ popup chọn.
    private func handleSaveTap() {
        guard canSave, !isSaving else { return }
        if case .edit(let originalPattern, _, _, _) = mode, pattern.trimmed == originalPattern {
            performSubmit(scope: effectiveScope, replacing: originalPattern)
            return
        }
        askingSave = true
    }

    /// Sửa (đã đổi mẫu) ⇒ Thay / Lưu thêm; thêm ⇒ ba bộ theo thứ tự ưu tiên riêng → tên chương → chung.
    private var saveChoices: [SaveChoicePopup.Choice] {
        if case .edit(_, _, let sourceLine, _) = mode {
            return [
                .init(id: "replace", title: "Thay rule cũ", detail: "Sửa đúng dòng \(sourceLine), mẫu cũ mất"),
                .init(id: "addNew", title: "Lưu thêm rule mới", detail: "Giữ nguyên rule cũ")
            ]
        }
        let hasBook = !(contextBookId ?? "").isEmpty
        return [
            .init(
                id: "book",
                title: "Bộ riêng truyện",
                detail: hasBook ? "Chỉ áp cho truyện đang mở" : "Chưa rõ truyện đang mở",
                isEnabled: hasBook
            ),
            .init(id: "chapterTitle", title: "Bộ rule tên chương", detail: "Áp khi dịch tên chương"),
            .init(id: "global", title: "Bộ chung", detail: "Áp cho mọi truyện")
        ]
    }

    private var initialSaveChoiceID: String {
        if case .edit = mode { return "replace" }
        switch saveScope {
        case .book: return (contextBookId ?? "").isEmpty ? "global" : "book"
        case .chapterTitle: return "chapterTitle"
        case .global: return "global"
        }
    }

    /// Chạy sau khi popup đóng hẳn (`saveChoicePopup`) — lưu thành công thì `performSubmit` đóng sheet.
    private func handleSaveChoice(_ id: String) {
        if case .edit(let originalPattern, _, _, _) = mode {
            performSubmit(scope: effectiveScope, replacing: id == "replace" ? originalPattern : nil)
            return
        }
        switch id {
        case "book":
            guard let contextBookId, !contextBookId.isEmpty else { return }
            submit(to: .book(contextBookId))
        case "chapterTitle":
            submit(to: .chapterTitle)
        default:
            submit(to: .global)
        }
    }

    private func submit(to scope: QuickTranslationRuleScope) {
        saveScope = scope
        performSubmit(scope: scope, replacing: nil)
    }

    /// Lưu thật vào một phạm vi cụ thể.
    ///
    /// Mẫu đã có trong phạm vi đó thì **đè vế phải** và giữ nguyên vị trí dòng; chưa có thì thêm mới —
    /// `QuickTranslationRuleRecordStore.upsert`, hoặc `replacing` khi thay chỗ một rule đang sửa — nên không có nhánh
    /// "trùng mẫu thì báo lỗi" nào.
    private func performSubmit(scope: QuickTranslationRuleScope, replacing: String?) {
        let key = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, !isSaving else { return }
        let submitted = currentDraft
        let value = replacement
        isSaving = true
        Task { @MainActor in
        let outcome = await onSubmit(key, value, scope, replacing)
        isSaving = false
        switch outcome {
        case .success:
            errorText = nil
            if currentDraft == submitted {
                QuickTranslationRuleDraftStore.shared.clear(id: mode.id, matching: submitted)
                dismiss()
            }
        case .rejected(let issues):
            if let first = issues.first {
                errorText = "Dòng \(first.sourceLine) — \(first.code.rawValue): \(first.message)"
            } else {
                errorText = "Rule không hợp lệ"
            }
        case .failure(let message):
            errorText = message
        }
        }
    }
}
