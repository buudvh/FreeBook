import SwiftUI

public enum SuggestionChipCategory: String, Sendable {
    case name       // Từ điển Names -> Chữ trắng, viền đỏ nhạt
    case vietPhrase // Từ điển VietPhrase -> Chữ trắng, viền xanh nhạt
    case pronoun    // Từ điển Pronouns (chỉ có bản chung, không badge) -> Chữ trắng, viền tím
    case hanViet    // Phiên âm Hán Việt -> Giữ nguyên (chữ xám sáng, viền xám mờ)

    public var borderColor: Color {
        switch self {
        case .name: return Color.red.opacity(0.55)
        case .vietPhrase: return Color(red: 0.45, green: 0.75, blue: 1.0).opacity(0.6)
        case .pronoun: return Color(red: 0.75, green: 0.35, blue: 0.95).opacity(0.7)
        case .hanViet: return Color.gray.opacity(0.45)
        }
    }

    public var textColor: Color {
        switch self {
        case .name, .vietPhrase, .pronoun: return Color.white
        case .hanViet: return Color(red: 0.75, green: 0.75, blue: 0.75)
        }
    }
}

public struct SuggestionChip: Identifiable, Hashable, Sendable {
    /// Phạm vi từ điển của nghĩa, vẽ thành badge `R` / `C` ở góc trên phải chip. Chỉ nguồn Names và VietPhrase
    /// mới có phạm vi (xem `ReaderView.suggestionChips(from:)`); Pronoun và Phiên âm không badge.
    public enum Scope: Sendable, Hashable {
        case book    // "(Riêng)" — badge R
        case global  // "(Chung)" — badge C

        public var badgeLetter: String {
            self == .book ? "R" : "C"
        }

        public var badgeBackground: Color {
            self == .book ? Color.red : Color(white: 0.25)
        }

        public var badgeTextColor: Color {
            self == .book ? Color.white : Color(white: 0.85)
        }
    }

    public let id = UUID()
    public let text: String
    public let category: SuggestionChipCategory
    /// `nil` = không badge (Pronoun, Phiên âm). `var` để khi gộp nghĩa trùng thì nâng được badge.
    public var scope: Scope?

    public init(text: String, category: SuggestionChipCategory, scope: Scope? = nil) {
        self.text = text
        self.category = category
        self.scope = scope
    }
}

struct ReaderDefinitionOverlayView: View {
    @Binding var isPresented: Bool
    let selectedTheme: ReaderTheme
    let originalSentence: String
    @Binding var selectedWordOffset: Int
    @Binding var selectedWordLength: Int
    let translationTokens: [TranslationWordToken]
    @Binding var customMeaning: String
    @Binding var saveTarget: DefinitionSaveTarget
    @Binding var saveToBookSpecific: Bool
    let pinnedSaveAsNameType: Bool
    let pinnedSaveToBookSpecific: Bool
    let onPinNameType: (Bool) -> Void
    let onPinScope: (Bool) -> Void
    let suggestionChips: [SuggestionChip]
    let searchEngines: [SearchEngine]
    let selectedTextForDefinition: String
    let bookId: String
    @Binding var dictionaryMatches: [DictionaryMatchInfo]
    @Binding var translationMode: String
    @Binding var showingManageDefinitionsSheet: Bool

    let onExpandSelectionLeft: () -> Void
    let onShrinkSelectionLeft: () -> Void
    let onShrinkSelectionRight: () -> Void
    let onExpandSelectionRight: () -> Void
    let onUpdateEditorFromSelection: () -> Void
    let onFormatMeaning: (String, String) -> String
    let onSaveDefinition: () -> Void
    let onPerformQuickLookup: (SearchEngine) -> Void
    let onOpenSearchEngineConfig: () -> Void
    let onGetDictionaryMatches: (String) -> [DictionaryMatchInfo]
    let onGetHanViet: (String) -> String
    var onApplyTranslation: (() -> Void)? = nil

    // Check rule gộp vào đây ở 1.3.334 — xem `ReaderDefinitionOverlayView+Rules.swift`.
    let ruleTraces: [QuickTranslationRuleTrace]
    @Binding var focusedRuleTraceID: String?
    let isRuleFeatureEnabled: Bool
    let hasAnyRuleSet: Bool
    var isLoadingDefinition = false
    var isLoadingRules = false
    var isSaving = false
    let onRuleAction: (QuickTranslationRuleTrace, ReaderRuleAction) -> Void
    let onAddRule: () -> Void

    /// `@State` phải khai trong struct chính: extension không thêm được stored property.
    @State internal var ruleActionTarget: QuickTranslationRuleTrace? = nil
    @State internal var showingRuleActions = false
    @State internal var ruleScrollTrigger: Int = 0
    /// Một nút của cụm nút dịch (QT / Nhật · Anh / tiện ích) đang chạy ⇒ vòng xoay thay nút xoá, chữ cũ trong ô nghĩa mờ đi.
    @State private var isTranslatingMeaning = false

    /// Bố cục 1.3.1205 (anh Bửu duyệt mockup https://claude.ai/artifact/UfYyo4ohGyp4dYYSQxNewb): **6 khối, khối nào cũng
    /// cao cố định** — header (Dịch · ⧉ chép chữ gốc · 🔍 Tra ⌄), thẻ câu gốc + token, thẻ ô nghĩa 2 dòng + aa…AA, hàng
    /// chip Nghĩa, thẻ Rule (dòng nghĩa rule, dưới là chip "#dòng" + ⊕ — đổi chỗ 2026-12-05), hàng cuối NE|VP|PN · R|C · Lưu. Không hàng nào xổ ra / chèn
    /// thêm khi thao tác (luật "thành phần cố định" — `ui-conventions.md`); dải công cụ tra cứu cuối panel cũ thành menu Tra.
    var body: some View {
        VStack(spacing: 8) {
            headerView
            originalCardView
            meaningCardView
            suggestionChipsView
            ruleCardView
            footerView
        }
        // Nền panel luôn xám đậm (`ReaderView+SelectionSheets`; truyện tranh nền tối) ⇒ màu hệ thống theo tông tối.
        .environment(\.colorScheme, .dark)
        // Lề ngang do nơi trình bày (`ReaderView+SelectionSheets` / `ComicDefinitionSheet` đệm 16 như màn Sửa từ) — 1.3.1206
        // bỏ lề 20 của riêng panel (anh Bửu: "Màn dịch padding lớn quá" — cộng lại 36 mỗi bên). Khoảng trên chỉ chừa thanh
        // kéo của sheet (trước 25 = chỗ capsule giả cũ). Nấc sheet do `.fittedSheet` đo, không khai ở đây.
        .padding(.top, 14)
        // Nền trong suốt (màu là của sheet — `ReaderView+SelectionSheets`) nhưng vẫn nhận chạm để tắt bàn phím.
        .background(Color.clear.contentShape(Rectangle()).onTapGesture { KeyboardDismissPreference.dismissOnTapOutsideIfEnabled() })
        .confirmationDialog(
            ruleActionTarget.map { "Rule dòng \($0.sourceLine) · \($0.scope.longLabel)" } ?? "Rule",
            isPresented: $showingRuleActions,
            titleVisibility: .visible,
            presenting: ruleActionTarget
        ) { trace in
            ruleActionButtons(for: trace)
        } message: { trace in
            Text("\(trace.pattern)\n→ \(trace.replacement)")
        }
        .sheet(isPresented: $showingManageDefinitionsSheet) {
            Group {
                ManageDefinitionsView(
                    word: selectedTextForDefinition,
                    bookId: bookId,
                    matches: $dictionaryMatches,
                    onChanged: {
                        onApplyTranslation?()
                    }
                )
            }
            .appGlassSheet()
        }
    }

    /// "Dịch" + ⧉ chép chữ gốc đang chọn + menu Tra (thay dải công cụ tra cứu cuối panel cũ). Không có nút ✕ (1.3.608):
    /// sheet gốc đóng bằng vuốt xuống / chạm vùng mờ.
    private var headerView: some View {
        HStack(spacing: 8) {
            Text("Dịch")
                .font(.system(size: HeaderMetrics.rowTitleFontSize, weight: .bold))
            Spacer(minLength: 8)
            DefinitionHeaderActions(
                copyText: selectedTextForDefinition,
                engines: searchEngines,
                onLookup: onPerformQuickLookup,
                onEditEngines: onOpenSearchEngineConfig
            )
        }
        .frame(height: 30)
    }

    // MARK: - Thẻ câu gốc + token

    private var originalCardView: some View {
        VStack(spacing: 5) {
            HStack(spacing: 6) {
                SelectionChevronPill(
                    leftLabel: "Mở rộng sang trái", left: onExpandSelectionLeft,
                    rightLabel: "Thu hẹp bên trái", right: onShrinkSelectionLeft
                )
                originalSentenceView
                SelectionChevronPill(
                    leftLabel: "Thu hẹp bên phải", left: onShrinkSelectionRight,
                    rightLabel: "Mở rộng sang phải", right: onExpandSelectionRight
                )
            }
            .frame(height: 30)
            Divider()
            translatedTokensRowView
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .definitionCard()
    }

    /// Cụm của rule đang chọn ở thẻ Rule tô **một dải liền** (anh Bửu duyệt mockup https://claude.ai/artifact/24mDqWGaNdV3azNwJ2DYFX,
    /// 2026-12-05: "bôi liền màu như màu background của hàng nghĩa") — màu nhấn 25 % như phần chọn của hàng nghĩa, góc
    /// vuông, sát mép chữ đầu / cuối, phủ cả khe 2 pt giữa các chữ trong cụm. Trước đó mỗi chữ một ô xanh lá bo 3.
    private var originalSentenceView: some View {
        let ruleRange = focusedRuleRange
        let sentenceLength = (originalSentence as NSString).length
        return ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                // Khe 2 pt giữa các chữ là đệm phải của từng ô (không dùng `spacing`) để dải rule phủ được khe bên trong cụm.
                HStack(spacing: 0) {
                    // Mỗi ô một chữ trọn (1.3.1080): chữ ngoài BMP dài 2 đơn vị UTF-16 vẫn là một ô.
                    ForEach(ComposedTextSelection.cells(in: originalSentence)) { cell in
                        let index = cell.range.location
                        let isSelected = cell.overlaps(NSRange(location: selectedWordOffset, length: selectedWordLength))
                        // Dải rule **độc lập** với vùng chọn nên bấm chip không đổi cụm đang tra nghĩa.
                        let inRuleSpan = ruleRange.map(cell.overlaps) ?? false
                        let cellEnd = NSMaxRange(cell.range)
                        let gapAfter: CGFloat = cellEnd < sentenceLength ? 2 : 0
                        // Ô kế tiếp còn trong cụm ⇒ khe sau ô này thuộc dải.
                        let bandCoversGap = inRuleSpan && ruleRange.map { cellEnd < NSMaxRange($0) } == true
                        Text(cell.text)
                            .font(.system(size: 17))
                            .bold(isSelected)
                            .underline(isSelected, color: .accentColor)
                            .foregroundColor(isSelected ? .white : Color.white.opacity(0.45))
                            .padding(.trailing, bandCoversGap ? gapAfter : 0)
                            .background(inRuleSpan ? Color.accentColor.opacity(0.25) : Color.clear)
                            .padding(.trailing, bandCoversGap ? 0 : gapAfter)
                            .id("orig-\(index)")
                            .onTapGesture {
                                selectedWordOffset = index
                                selectedWordLength = cell.range.length
                                onUpdateEditorFromSelection()
                            }
                    }
                }
            }
            .onChange(of: selectedWordOffset) { _, _ in
                withAnimation {
                    proxy.scrollTo("orig-\(selectedWordOffset)", anchor: .center)
                }
            }
            .onChange(of: ruleScrollTrigger) { _, _ in
                withAnimation {
                    proxy.scrollTo("orig-\(selectedWordOffset)", anchor: .center)
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    withAnimation {
                        proxy.scrollTo("orig-\(selectedWordOffset)", anchor: .center)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Hàng nghĩa viết liền, phần chọn một dải tô liền (`TranslatedTokenLine`, 2026-12-05); bấm chip rule cuộn lại tới
    /// phần chọn.
    private var translatedTokensRowView: some View {
        TranslatedTokenLine(
            tokens: translationTokens,
            selection: NSRange(location: selectedWordOffset, length: selectedWordLength),
            foreground: .white,
            scrollTrigger: ruleScrollTrigger
        ) { token in
            selectedWordOffset = token.originalOffset
            selectedWordLength = token.originalLength
            onUpdateEditorFromSelection()
        }
    }

    // MARK: - Thẻ ô nghĩa + aa…AA

    /// Ô nghĩa luôn 2 dòng; dán / xoá luôn có mặt (xoá mờ khi ô trống, đang tra / đang dịch thì thành vòng xoay cùng chỗ);
    /// hàng dưới aa…AA + cụm nút dịch QT · Nhật · Anh · tiện ích (`MeaningTranslateButtonRow`, 2026-12-05) + ⚙ Quản lý nghĩa.
    private var meaningCardView: some View {
        let isEmpty = customMeaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                TextField("Nhập nghĩa dịch...", text: $customMeaning, axis: .vertical)
                    .lineLimit(2, reservesSpace: true)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(false)
                    .padding(.top, 4)
                    .opacity(isTranslatingMeaning ? 0.45 : 1)
                    .onChange(of: customMeaning) { _, newValue in
                        if newValue.contains("\n") || newValue.contains("\r") {
                            customMeaning = newValue.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
                        }
                    }

                Button(action: pasteFromClipboard) {
                    AppGlyph.paste.image(size: 17)
                        .foregroundColor(.secondary)
                        .frame(width: 32, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dán từ clipboard")

                if isLoadingDefinition || isTranslatingMeaning {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 32, height: 30)
                } else {
                    Button(action: { customMeaning = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                            .frame(width: 32, height: 30)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(customMeaning.isEmpty)
                    .opacity(customMeaning.isEmpty ? 0.35 : 1)
                    .accessibilityLabel("Xoá nghĩa")
                }
            }
            .padding(.leading, 11)
            .padding(.trailing, 4)
            .padding(.vertical, 5)
            .frame(minHeight: 58, alignment: .top)

            Divider()

            HStack(spacing: 6) {
                TextCaseButtonGroup(isDisabled: isEmpty) { style in
                    customMeaning = onFormatMeaning(customMeaning, style)
                }
                MeaningTranslateButtonRow(
                    sourceText: selectedTextForDefinition,
                    bookId: bookId.isEmpty ? nil : bookId,
                    isBusy: $isTranslatingMeaning
                ) { customMeaning = $0 }
                Button(action: { showingManageDefinitionsSheet = true }) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(width: 32, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Quản lý nghĩa từ")
            }
            .padding(.horizontal, 6)
            .frame(height: 36)
        }
        .definitionCard()
    }

    // MARK: - Hàng chip Nghĩa

    private var suggestionChipsView: some View {
        HStack(spacing: 8) {
            Text("Nghĩa")
                .definitionRowLabel()
            // Badge R/C nhô lên trên phải chip; padding âm ở trên để khung cuộn lấn lên khoảng trống giữa các khối: chip
            // vẫn nằm giữa hàng, hàng vẫn cao 36.
            MeaningSuggestionChipRow(chips: suggestionChips) { customMeaning = $0.text }
                .padding(.top, -ChipCornerBadge.inset)
        }
        .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36, alignment: .leading)
    }

    private func pasteFromClipboard() {
        guard let pasted = UIPasteboard.general.string,
              !pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            ToastManager.shared.show(message: "Không có nội dung trong clipboard", type: .info)
            return
        }
        customMeaning = pasted.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
    }
}
