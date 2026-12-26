import SwiftUI

/// Hai panel bôi đen của Reader — **Dịch**, **Xoá từ rác** (Copy nội dung gốc đã bỏ ở 1.3.1212) — trình bày bằng
/// `.sheet` gốc. Trước đây là overlay tự dựng trong `ZStack` của `ReaderView` (capsule giả,
/// `DragGesture` > 50pt thì đóng); nay có thanh kéo hệ thống, kéo bám ngón tay, chạm vùng mờ là đóng.
///
/// Bất biến:
/// - Mỗi sheet mở ở nấc cao đúng bằng nội dung (`.fittedSheet(_:measuring: .content)`, cơ chế chuẩn 1.3.1191), như panel cũ, vuốt lên được toàn màn.
///   Chiều cao đo được giữ ở `@State` của `ReaderView` để lần mở sau không nháy giá trị tạm.
/// - Không có nút ✕ ở tiêu đề (1.3.608): đóng bằng vuốt xuống / chạm vùng mờ.
/// - Hậu xử lý khi đóng nằm ở `.onChange(of: showingDefinitionSheet / showingJunkDeleteSheet)` của
///   `ReaderView`, áp cho **mọi** đường đóng (kéo xuống, chạm vùng mờ, lưu xong, nút trong panel). Không thêm đường
///   đóng nào khác ở đây.
/// - Presentation con của panel Dịch (sửa/thêm rule, cấu hình công cụ tìm, tra cứu nhanh) phải gắn
///   **trong** sheet Dịch: một view đang trình bày sheet thì không trình bày thêm được sheet thứ hai.
///   Tra cứu từ nút "Tìm" của menu bôi đen (lúc chưa có sheet nào) vẫn đi `lookupRoute` ở `ReaderView`.
///
/// Panel Dịch: `ruleTraces` được `refreshRuleTraces()` làm mới khi mở panel **hoặc** khi dữ liệu rule
/// (chung hoặc riêng của truyện đang đọc) thay đổi. Khi mở rộng / thu hẹp vùng chọn token, rule traces
/// **không** load lại. Đóng panel mà `didChangeRuleData` bật thì phải `applyTranslation()` — xem
/// `openDefinitionPanel()` / `handleDefinitionPanelClosed()` ở `ReaderView+RuleTools.swift`.
@MainActor
extension ReaderView {

    /// Gắn các sheet chọn chữ và popup "Chi tiết sách" lên tầng trình bày của `ReaderView` (gọi từ `readerSheetLayer`). Mỗi sheet một
    /// property riêng để trình biên dịch suy luận kiểu từng phần, không vượt ngân sách type-check.
    func withSelectionSheets<Base: View>(_ base: Base) -> some View {
        withCoveredTTSCatchUp(base)
            .sheet(isPresented: $showingDefinitionSheet) {
                definitionSheetContent
            }
            .sheet(isPresented: $showingJunkDeleteSheet) {
                junkDeleteSheetContent
            }
            .bookInfoSheet(item: $bookInfoRequest, coversScreen: $bookInfoCoversReader)
    }

    /// Xám đậm cho **mọi** theme, và ba view nội dung không tô nền riêng ⇒ vùng đệm và nội dung cùng một màu
    /// (1.3.608). Không theo theme Sáng/Trầm ấm: chữ và chip của panel làm cho nền tối.
    private var selectionSheetBackground: Color {
        Color(red: 0.12, green: 0.12, blue: 0.14)
    }

    // MARK: - Dịch

    private var definitionSheetContent: some View {
        definitionPanelView
            .padding([.horizontal, .bottom])
            .fittedSheet("Panel Dịch", followsContent: true, measuring: .content)
            .selectionSheetChrome(selectionSheetBackground)
            .sheet(item: $ruleEditorMode) { mode in
                Group {
                    QuickTranslationRuleEditorSheet(
                        mode: mode,
                        defaultScope: defaultRuleEditorScope(for: mode),
                        contextBookId: bookId
                    ) { pattern, replacement, scope, replacing in
                        await saveRuleFromEditor(pattern: pattern, replacement: replacement, scope: scope, replacing: replacing)
                    }
                }
                .appGlassSheet()
            }
            .sheet(isPresented: $showingSearchEnginesConfigSheet, onDismiss: { searchEngines = SearchEngine.loadEngines() }) {
                Group {
                    NavigationStack { SearchEnginesConfigView(isPresentedAsSheet: true, editor: searchEngineEditor) }
                        .presentationDragIndicator(.visible)
                }
                .appGlassSheet()
            }
            .fullScreenCover(item: $definitionLookupRoute) { route in
                BypassWebView(
                    urlString: route.urlString
                )
            }
    }

    private var definitionPanelView: ReaderDefinitionOverlayView {
        ReaderDefinitionOverlayView(
            isPresented: $showingDefinitionSheet,
            selectedTheme: selectedTheme,
            originalSentence: originalSentence,
            selectedWordOffset: $selectedWordOffset,
            selectedWordLength: $selectedWordLength,
            translationTokens: translationTokens,
            customMeaning: definitionMeaningBinding,
            saveTarget: $saveTarget,
            saveToBookSpecific: $saveToBookSpecific,
            pinnedSaveAsNameType: pinnedSaveAsNameType,
            pinnedSaveToBookSpecific: pinnedSaveToBookSpecific,
            onPinNameType: { isName in
                pinnedSaveAsNameType = isName
                saveTarget = DefinitionSaveTarget(pinnedAsName: isName)
                ToastManager.shared.show(message: "Đã ghim mặc định Loại: \(isName ? "Names" : "VP")", type: .success)
            },
            onPinScope: { isBook in
                pinnedSaveToBookSpecific = isBook
                saveToBookSpecific = isBook
                ToastManager.shared.show(message: "Đã ghim mặc định Phạm vi: \(isBook ? "Riêng" : "Chung")", type: .success)
            },
            suggestionChips: suggestionChips,
            searchEngines: searchEngines,
            selectedTextForDefinition: selectedTextForDefinition,
            bookId: bookId,
            dictionaryMatches: $dictionaryMatches,
            translationMode: $translationMode,
            showingManageDefinitionsSheet: $showingManageDefinitionsSheet,
            onExpandSelectionLeft: expandSelectionLeft,
            onShrinkSelectionLeft: shrinkSelectionLeft,
            onShrinkSelectionRight: shrinkSelectionRight,
            onExpandSelectionRight: expandSelectionRight,
            onUpdateEditorFromSelection: updateEditorFromSelection,
            onFormatMeaning: formatMeaning,
            onSaveDefinition: saveDefinition,
            // Bọc closure chứ **không** truyền thẳng `performQuickLookup`: hàm đó có tham số
            // `query` mặc định, mà một function reference kèm default argument **không** tự
            // chuyển sang `(SearchEngine) -> Void` — truyền thẳng là lỗi biên dịch.
            onPerformQuickLookup: { performQuickLookup(using: $0) },
            onOpenSearchEngineConfig: {
                showingSearchEnginesConfigSheet = true
            },
            // Overlay chỉ gọi closure này sau khi màn quản lý định nghĩa báo có thay đổi ⇒
            // tính lại chip cùng lúc với `dictionaryMatches` để gợi ý không bị cũ.
            onGetDictionaryMatches: { _ in dictionaryMatches },
            onGetHanViet: { getHanViet(for: $0) },
            onApplyTranslation: { loadDefinitionData() },
            ruleTraces: ruleTraces,
            focusedRuleTraceID: $focusedRuleTraceID,
            isRuleFeatureEnabled: definitionSession.rulesEnabled,
            hasAnyRuleSet: definitionSession.hasRules,
            isLoadingDefinition: definitionSession.loading,
            isLoadingRules: definitionSession.loadingRules,
            isSaving: definitionSession.saving,
            onRuleAction: { trace, action in handleRuleAction(trace, action) },
            // Điền sẵn **cả hai** ô: mẫu = cụm gốc đang chọn, nghĩa = đúng chữ đang có trong ô
            // nhập nghĩa của panel này (kể cả nghĩa người dùng vừa sửa tay).
            onAddRule: {
                ruleEditorMode = .add(
                    prefilledPattern: selectedOriginalText(),
                    prefilledReplacement: customMeaning.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }
        )
    }

    // MARK: - Xoá từ rác

    private var junkDeleteSheetContent: some View {
        junkDeletePanelView
            .padding([.horizontal, .bottom])
            .fittedSheet("Panel Xoá từ rác", followsContent: true, measuring: .content)
            .selectionSheetChrome(selectionSheetBackground)
    }

    private var junkDeletePanelView: ReaderJunkDeleteOverlayView {
        ReaderJunkDeleteOverlayView(
            isPresented: $showingJunkDeleteSheet,
            originalSentence: originalSentence,
            selectedWordOffset: $selectedWordOffset,
            selectedWordLength: $selectedWordLength,
            translationTokens: translationTokens,
            junkPatternInput: $junkPatternInput,
            onExpandSelectionLeft: expandSelectionLeft,
            onShrinkSelectionLeft: shrinkSelectionLeft,
            onShrinkSelectionRight: shrinkSelectionRight,
            onExpandSelectionRight: expandSelectionRight,
            onUpdateEditorFromSelection: updateEditorFromSelection,
            onConfirmDelete: { pattern in
                confirmDeleteJunk(pattern)
            }
        )
    }
}
