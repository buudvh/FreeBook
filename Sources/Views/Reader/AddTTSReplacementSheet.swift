import SwiftUI

/// Sheet **"Thêm thay thế TTS"** mở từ menu bôi đen trong Reader.
///
/// Luật (user chốt 2026-09-30):
/// - `pattern` = text đang bôi đen; ô **Chuỗi thay thế LUÔN rỗng khi mở** — cố ý **không** điền sẵn từ rule
///   đã có (bản cũ điền sẵn ở `init`, và `onChange(of: pattern)` cũng điền lại; **cả hai đã bỏ**).
/// - Dưới ô nhập là **chip gợi ý** (`TTSReplacementSuggestionSection`, dùng chung với sheet sửa quy tắc và sheet sửa
///   từ điển phiên âm): mỗi rule đang có cho `pattern` đó (không phân biệt hoa thường, 1.3.978), lấy từ **cả 2 tầng**, badge **R** (riêng truyện)
///   / **C** (chung), tầng riêng xếp trước. Bấm chip ⇒ nhập `replacement` của rule đó **và** đặt công tắc bật/tắt
///   theo `isEnabled` của rule đó.
/// - Rule đang **tắt** ⇒ chip **mờ**, nhìn ra trạng thái mà không phải bấm thử.
/// - Sau chip rule là chip **phiên âm JP / EN** của `pattern` (1.3.974, chỉ hiện khi từ có phiên âm): bấm ⇒ điền
///   chuỗi thay thế **và bật** công tắc kích hoạt.
/// - Bấm **Lưu** ⇒ chọn **Lưu riêng** hoặc **Lưu chung** (đúng 2 lựa chọn, không có "lưu cả hai").
/// - **Kiểm tra** (1.3.920, `TTSReplacementRuleValidator`): mẫu rỗng / có khoảng trắng đầu-cuối thì Lưu bị tắt. Từ 1.3.1213
///   mẫu được là **cụm** nhiều từ, có khoảng trắng / dấu ở giữa (luật cụm của `TTSReplacementPlan`). Không xét trùng mẫu ở
///   đây — chip R/C đã cho thấy luật trùng của cả hai tầng.
///
/// **Bố cục thẻ kiểu panel Dịch** (1.3.1210, anh Bửu duyệt mockup https://claude.ai/artifact/BbQo8UaMetKkmf6Thyb3o2 — "Thêm
/// vẽ lại màn edit", "bấm lưu sẽ hiện option lưu", "hiển thị kiểu popup như nhập file"): trước là `Form` 4 section, `Menu`
/// "Lưu" ở header và mục Kiểm tra cao thấp theo số lỗi. Nay: header + ⧉ chép chuỗi gốc, thẻ "Gốc", thẻ "Đọc thành" 2 dòng
/// kèm hàng công tắc "Kích hoạt thay thế", hàng "Gợi ý" cao cố định, **dòng trạng thái giữ chỗ** (lỗi / cảnh báo kiểm tra
/// đầu tiên, hết lỗi thì tóm tắt), hàng cuối nút "Lưu" ⇒ popup giữa màn Riêng truyện này / Chung (`saveChoicePopup`).
/// **Sheet đo trước** (`.glassPremeasuredSheet` ở `ReaderView`) — mọi hàng cao cố định nên chip nạp sau không đổi cao.
struct AddTTSReplacementSheet: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions
    @State private var pattern = ""
    @State private var replacement = ""
    @State private var isEnabled = true
    /// Chip phiên âm JP / EN của `pattern` — nạp ngoài main thread bởi `phoneticSuggestions(for:mode:into:)`.
    @State private var phoneticSuggestions: [TTSPhoneticSuggestion] = []
    /// Popup chọn tầng lưu (bấm "Lưu" ở hàng cuối).
    @State private var askingScope = false

    private let bookId: String?
    private let bookRules: [TTSReplacementRule]
    private let globalRules: [TTSReplacementRule]
    private let onSave: (String, String, Bool, TTSReplacementScope) -> Void

    init(
        initialPattern: String,
        existingRules: [TTSReplacementRule],
        bookRules: [TTSReplacementRule],
        bookId: String?,
        onSave: @escaping (String, String, Bool, TTSReplacementScope) -> Void
    ) {
        self.bookId = bookId
        self.bookRules = bookRules
        self.globalRules = existingRules
        self.onSave = onSave
        // Vùng bôi đen hay dính dấu cách ở mép; mẫu có dấu cách là luật sai nên cắt sẵn.
        _pattern = State(initialValue: initialPattern.trimmingCharacters(in: .whitespacesAndNewlines))
        _replacement = State(initialValue: "")
        _isEnabled = State(initialValue: true)
    }

    /// Chip rule cho **đúng** `pattern` đang có trong ô nhập: rule riêng trước, rồi rule chung. Tính lại theo
    /// `pattern` nên sửa ô chuỗi gốc là danh sách chip đổi theo.
    private var ruleChips: [TTSReplacementSuggestionSection.RuleChip] {
        TTSReplacementSuggestionSection.ruleChips(
            pattern: pattern,
            bookId: bookId,
            bookRules: bookRules,
            globalRules: globalRules
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GlassSheetTitleBar("Thêm thay thế TTS") {
                DefinitionCopyButton(text: pattern, accessibilityLabel: "Chép chuỗi gốc")
            }
            patternCard
            replacementCard
            TTSReplacementSuggestionSection(
                mode: .replacementRule,
                rules: ruleChips,
                phonetic: phoneticSuggestions,
                style: .labeledRow
            ) { text, enabled in
                replacement = text
                isEnabled = enabled
            }
            DefinitionStatusLine(text: status.text, tone: status.tone, systemImage: status.systemImage)
            DefinitionFooterBar(title: "Lưu", isEnabled: !hasError && !pattern.trimmed.isEmpty) { askingScope = true }
        }
        .glassSheetContentPadding()
        .phoneticSuggestions(for: pattern, mode: .replacementRule, into: $phoneticSuggestions)
        .saveChoicePopup(
            isPresented: $askingScope,
            title: "Lưu thay thế TTS",
            message: "\(pattern.trimmed) ⇒ \(replacement.trimmed.isEmpty ? "(bỏ trống)" : replacement.trimmed)",
            messageSystemImage: "arrow.left.arrow.right",
            choices: scopeChoices,
            initialID: hasBookLayer ? "book" : "global"
        ) { id in
            save(id == "book" ? .book(bookId ?? "") : .global)
        }
    }

    // MARK: - Thẻ

    private var patternCard: some View {
        HStack(spacing: 2) {
            Text("Gốc")
                .definitionRowLabel()
            TextField("Chuỗi gốc", text: $pattern)
                .font(.system(size: 17))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button { pattern = "" } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.secondary)
                    .frame(width: 32, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(pattern.isEmpty)
            .opacity(pattern.isEmpty ? 0.35 : 1)
            .accessibilityLabel("Xoá chuỗi gốc")
        }
        .padding(.leading, 11)
        .padding(.trailing, 4)
        .frame(height: 44)
        .definitionCard()
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.red.opacity(hasError ? 0.7 : 0), lineWidth: 1)
        )
    }

    /// Ô "Đọc thành" 2 dòng + hàng công tắc trong cùng một thẻ (mockup) — công tắc luôn có mặt.
    private var replacementCard: some View {
        VStack(spacing: 0) {
            DefinitionTextCard(placeholder: "Đọc thành…", text: $replacement, isCardStyled: false)
            Divider()
                .padding(.leading, 11)
            Toggle(isOn: $isEnabled) {
                Text("Kích hoạt thay thế")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.leading, 11)
            .padding(.trailing, 10)
            .frame(height: 40)
        }
        .definitionCard()
    }

    // MARK: - Trạng thái / lưu

    /// Lỗi / cảnh báo của mẫu đang gõ — chính mẫu sẽ lưu (không cắt dấu cách: dấu cách ở mép là lỗi phải thấy).
    private var issues: [TTSReplacementRuleValidator.Issue] {
        TTSReplacementRuleValidator.issues(pattern: pattern, replacement: replacement)
    }

    private var hasError: Bool {
        issues.contains { $0.severity == .error }
    }

    /// Một câu giữ chỗ: lỗi đầu tiên (đỏ) > cảnh báo đầu tiên (cam) > tóm tắt (xám).
    private var status: (text: String, tone: DefinitionStatusLine.Tone, systemImage: String?) {
        let current = issues
        if let error = current.first(where: { $0.severity == .error }) {
            return (error.message, .error, nil)
        }
        if let warning = current.first {
            return (warning.message, .warning, nil)
        }
        return (summaryText, .info, "")
    }

    private var summaryText: String {
        let trimmed = replacement.trimmed
        let effect = trimmed.isEmpty ? "Đọc bỏ trống \(pattern.trimmed)" : "Thay \(pattern.trimmed) ⇒ \(trimmed)"
        return effect + (isEnabled ? "" : " · đang tắt")
    }

    private var hasBookLayer: Bool {
        !(bookId ?? "").isEmpty
    }

    private var scopeChoices: [SaveChoicePopup.Choice] {
        [
            .init(
                id: "book",
                title: "Riêng truyện này",
                detail: hasBookLayer ? "Chỉ đọc thay trong truyện đang mở" : "Chưa rõ truyện đang mở",
                isEnabled: hasBookLayer
            ),
            .init(id: "global", title: "Chung — mọi truyện", detail: "Đọc thay ở mọi truyện; bản riêng cùng chữ vẫn thắng")
        ]
    }

    private func save(_ scope: TTSReplacementScope) {
        let trimmed = pattern.trimmed
        guard !trimmed.isEmpty else { return }
        onSave(trimmed, replacement, isEnabled, scope)
        if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() }
    }
}
