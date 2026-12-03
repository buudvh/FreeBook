import SwiftUI

/// Thẻ của màn thêm / sửa rule — **bố cục thẻ kiểu panel Dịch** (1.3.1210, anh Bửu duyệt mockup
/// https://claude.ai/artifact/BbQo8UaMetKkmf6Thyb3o2: "thẻ Mẫu, thẻ Bản dịch, thẻ Kiểm tra cao cố định 2 dòng; bấm Lưu hiện
/// popup"). Thay ba `Section` của `Form` cũ (`patternSection` / `replacementSection` / `editInfoSection`) và mục Kiểm tra
/// cao thấp theo số lỗi.
///
/// Giữ nguyên mọi công cụ nhập của 1.3.336–1.3.1063: ô nhập mẫu cấp con trỏ thật, dải chip token, bảng token (xuống dòng —
/// **không** thu về một hàng cuộn ngang như mockup vẽ gọn: 1.3.339 đã bỏ cuộn ngang vì token bị khuất mà không ai biết),
/// thanh min–max của token đang chọn — nay nằm trong **ô giữ chỗ cao cố định** (chưa chọn token thì hiện lời nhắc) nên
/// chạm token không đẩy các thẻ dưới xuống.
extension QuickTranslationRuleEditorSheet {

    /// Chiều cao ô giữ chỗ của thanh min–max: hàng cú pháp 26 + cách 8 + hai hàng min / max 2 × 32 + cách 6 ≈ 104.
    static let tokenBarSlotHeight: CGFloat = 104

    // MARK: - Thẻ Mẫu

    @ViewBuilder
    func patternCard(segments: [QuickTranslationRuleDraftAnalyzer.Segment]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 2) {
                Text("Mẫu")
                    .definitionRowLabel()
                Text(patternCardHint)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                cardIconButton("Chép mẫu", isDisabled: pattern.isEmpty, action: { copyText(pattern) }) {
                    AppGlyph.copy.image(size: 16)
                }
                cardIconButton("Dán vào mẫu", action: pastePatternFromClipboard) {
                    AppGlyph.paste.image(size: 16)
                }
                cardIconButton("Xoá mẫu", isDisabled: pattern.isEmpty, action: { setPattern("", caret: 0) }) {
                    Image(systemName: "xmark.circle.fill")
                }
            }
            .frame(height: 30)

            ZStack(alignment: .topLeading) {
                if pattern.isEmpty {
                    Text("第<n:1-6>章")
                        .font(.system(.body, design: .monospaced))
                        .foregroundColor(Color(uiColor: .placeholderText))
                        .allowsHitTesting(false)
                }
                QuickTranslationRulePatternField(
                    text: $pattern,
                    selectionStart: $selectionStart,
                    selectionLength: $selectionLength,
                    autoFocus: restoredFocus == .pattern,
                    keyboardSuggestionMode: .pattern
                ) { focused in
                    if focused {
                        focusedField = .pattern
                    } else if focusedField == .pattern {
                        focusedField = nil
                    }
                }
            }
            .frame(minHeight: 36, alignment: .topLeading)

            QuickTranslationRulePatternStripView(
                segments: segments,
                selectionStart: $selectionStart,
                selectionLength: $selectionLength,
                onDeleteBackward: deleteBackwardInPattern
            )

            Divider()

            QuickTranslationRuleTokenPaletteView(model: tokenPalette) { insertIntoPattern($0) }

            Divider()

            tokenBarSlot(segments: segments)
        }
        .padding(10)
        .definitionCard()
    }

    /// Sửa ⇒ "dòng N · bộ"; thêm ⇒ lời nhắc chạm token.
    private var patternCardHint: String {
        if case .edit(_, _, let sourceLine, let scope) = mode {
            return "dòng \(sourceLine) · \(scope.longLabel)"
        }
        return "chạm token để chỉnh"
    }

    @ViewBuilder
    private func tokenBarSlot(segments: [QuickTranslationRuleDraftAnalyzer.Segment]) -> some View {
        Group {
            if let segment = selectedTokenSegment(in: segments),
               let position = segment.tokenPosition,
               let spec = QuickTranslationRuleDraftAnalyzer.tokenSpec(of: segment.text) {
                QuickTranslationRuleTokenLengthBar(spec: spec) { updated in
                    applyTokenSpec(updated, tokenPosition: position)
                }
            } else {
                Text("Chạm một token trong mẫu để chỉnh độ dài, **AA** hoa nghĩa hoặc **?** cho phép vắng.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
            }
        }
        .frame(minHeight: Self.tokenBarSlotHeight, alignment: .top)
    }

    // MARK: - Thẻ Bản dịch

    /// Cùng khuôn thẻ Mẫu (1.3.1215, mockup kiểu C đã duyệt): hàng đầu nhãn + lời nhắc + chép / dán / xoá, ô nhập, dải chip
    /// `{i}` một hàng kèm trạng thái ngắn, vạch ngăn, aa…AA. Mọi hàng một dòng — chữ dài cắt "…".
    @ViewBuilder
    func replacementCard(analysis: QuickTranslationRuleDraftAnalyzer.Analysis) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 2) {
                Text("Dịch")
                    .definitionRowLabel()
                Text("chạm {i} để chèn")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4)
                cardIconButton("Chép bản dịch", isDisabled: replacement.isEmpty, action: { copyText(replacement) }) {
                    AppGlyph.copy.image(size: 16)
                }
                cardIconButton("Dán vào bản dịch", action: pasteReplacementFromClipboard) {
                    AppGlyph.paste.image(size: 16)
                }
                cardIconButton("Xoá bản dịch", isDisabled: replacement.isEmpty, action: clearReplacement) {
                    Image(systemName: "xmark.circle.fill")
                }
            }

            ZStack(alignment: .topLeading) {
                if replacement.isEmpty {
                    Text("Chương {0}")
                        .foregroundColor(Color(uiColor: .placeholderText))
                        .allowsHitTesting(false)
                }
                QuickTranslationRulePatternField(
                    text: $replacement,
                    selectionStart: $replacementSelectionStart,
                    selectionLength: $replacementSelectionLength,
                    autoFocus: restoredFocus == .replacement,
                    usesMonospacedFont: false,
                    keyboardSuggestionMode: .replacement(pattern: pattern)
                ) { focused in
                    if focused {
                        focusedField = .replacement
                    } else if focusedField == .replacement {
                        focusedField = nil
                    }
                }
            }
            .frame(minHeight: 36, alignment: .topLeading)

            QuickTranslationRuleCaptureChipsView(analysis: analysis, isCompact: true) { index in
                insertIntoReplacement("{\(index)}")
            }

            Divider()

            TextCaseButtonGroup(isDisabled: replacement.isEmpty) { style in
                replacement = TextCaseFormatter.format(replacement, style: style)
                reconcileReplacementSelection(after: replacement)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .definitionCard()
    }

    private func copyText(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        ClipboardCopier.copy(trimmed, message: "Đã chép \(trimmed)")
    }

    private func clearReplacement() {
        replacement = ""
        replacementSelectionStart = 0
        replacementSelectionLength = 0
    }

    // MARK: - Thẻ Kiểm tra (2 dòng cố định)

    /// Hai dòng giữ chỗ: lỗi lưu của store > lỗi cú pháp > cảnh báo; hết thì "Hợp lệ" + số `{i}`. Thừa ⇒ "+N" ở cuối dòng 2.
    @ViewBuilder
    func issuesCard(analysis: QuickTranslationRuleDraftAnalyzer.Analysis, storeError: String?) -> some View {
        let lines = Self.issueLines(analysis: analysis, storeError: storeError, isEmpty: pattern.trimmed.isEmpty)
        VStack(alignment: .leading, spacing: 4) {
            ForEach(0..<2, id: \.self) { index in
                issueRow(index < lines.count ? lines[index] : nil, extra: index == 1 ? max(0, lines.count - 2) : 0)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .definitionCard()
    }

    struct IssueLine {
        let text: String
        let tone: DefinitionStatusLine.Tone
        let systemImage: String
    }

    static func issueLines(
        analysis: QuickTranslationRuleDraftAnalyzer.Analysis,
        storeError: String?,
        isEmpty: Bool
    ) -> [IssueLine] {
        if isEmpty {
            return [IssueLine(text: "Nhập mẫu — chữ cố định làm neo + token", tone: .info, systemImage: "info.circle")]
        }
        var lines: [IssueLine] = []
        if let storeError, !storeError.isEmpty {
            lines.append(IssueLine(text: "Lưu thất bại: \(storeError)", tone: .error, systemImage: "externaldrive.badge.xmark"))
        }
        lines += analysis.hardIssues.map {
            IssueLine(text: "\($0.code.rawValue): \($0.message)", tone: .error, systemImage: "xmark.octagon.fill")
        }
        lines += analysis.warnings.map {
            IssueLine(text: "\($0.code.rawValue): \($0.message)", tone: .warning, systemImage: "exclamationmark.triangle.fill")
        }
        if lines.isEmpty {
            lines.append(IssueLine(text: "Hợp lệ — rule đủ điều kiện lưu", tone: .info, systemImage: "checkmark.seal.fill"))
        }
        return lines
    }

    private func issueRow(_ line: IssueLine?, extra: Int) -> some View {
        HStack(spacing: 6) {
            if let line {
                Image(systemName: line.systemImage)
                    .foregroundColor(line.systemImage == "checkmark.seal.fill" ? .green : line.tone.color)
                Text(line.text)
                    .foregroundColor(line.tone == .info ? .secondary : .primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
                if extra > 0 {
                    Text("+\(extra)")
                        .foregroundColor(.secondary)
                }
            }
        }
        .font(.caption)
        .frame(maxWidth: .infinity, minHeight: 18, maxHeight: 18, alignment: .leading)
    }

    // MARK: - Nút nhỏ trong thẻ

    func cardIconButton<Icon: View>(
        _ accessibility: String,
        isDisabled: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        Button(action: action) {
            icon()
                .foregroundColor(.secondary)
                .frame(width: 32, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.35 : 1)
        .accessibilityLabel(accessibility)
    }
}
