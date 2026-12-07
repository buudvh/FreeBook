import SwiftUI

/// Bố cục thẻ của màn Sửa từ / Thêm từ theo panel Dịch mới (1.3.1205 — anh Bửu: "cần sửa các màn edit khác học theo màn
/// dịch này", duyệt mockup https://claude.ai/artifact/UfYyo4ohGyp4dYYSQxNewb): thẻ chữ gốc + token, thẻ ô nghĩa 2 dòng
/// + aa…AA (+ cụm nút dịch QT · Nhật · Anh · tiện ích, ⚙ quản lý nghĩa), hàng chip "Nghĩa", (hàng phụ của danh sách / màn duyệt),
/// **một dòng trạng thái giữ chỗ cố định**, hàng cuối cụm R | C của danh sách + nút lưu. Không hàng nào xổ ra / chèn thêm
/// khi thao tác (luật "thành phần cố định" — `ui-conventions.md`): bút chì gõ lại chữ gốc **ngay tại hàng chữ gốc**, các
/// câu báo dồn vào dòng trạng thái (một câu, ưu tiên lỗi).
extension DictEntryEditSheet {

    // MARK: - Thẻ chữ gốc + token

    var originalCardView: some View {
        VStack(spacing: 5) {
            Group {
                if isEditingKey {
                    keyEditRow
                } else {
                    HStack(spacing: 6) {
                        SelectionChevronPill(
                            leftLabel: "Mở rộng sang trái", left: expandSelectionLeft,
                            rightLabel: "Thu hẹp bên trái", right: shrinkSelectionLeft
                        )
                        originalCharactersView
                        SelectionChevronPill(
                            leftLabel: "Thu hẹp bên phải", left: shrinkSelectionRight,
                            rightLabel: "Mở rộng sang phải", right: expandSelectionRight
                        )
                    }
                }
            }
            .frame(height: 30)
            Divider()
            translatedTokensRowView
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .definitionCard()
    }

    /// Ô gõ lại chữ gốc thay chỗ hàng chữ gốc (cùng chiều cao); Xong (Return) / bút chì ⇒ về hàng chữ để chọn một phần.
    private var keyEditRow: some View {
        HStack(spacing: 6) {
            TextField("Từ gốc (key)", text: $workingKey)
                .font(.system(size: 17))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($isKeyFieldFocused)
                .onSubmit { isEditingKey = false }

            if displayKey != trimmedOriginalKey, !isAddingListEntry {
                Button(action: { workingKey = originalKey }) {
                    Image(systemName: "arrow.uturn.backward.circle.fill")
                        .foregroundColor(.secondary)
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Trả lại từ gốc ban đầu")
            }
        }
        .padding(.horizontal, 6)
    }

    // MARK: - Thẻ ô nghĩa + aa…AA

    var meaningCardView: some View {
        let isEmpty = meaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                TextField(listMode?.meaningPlaceholder ?? "Nhập nghĩa dịch...", text: meaningBinding, axis: .vertical)
                    .focused($isMeaningFocused)
                    .lineLimit(2, reservesSpace: true)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(false)
                    .padding(.top, 4)
                    .opacity(isTranslatingMeaning ? 0.45 : 1)

                Button(action: pasteFromClipboard) {
                    AppGlyph.paste.image(size: 17)
                        .foregroundColor(.secondary)
                        .frame(width: 32, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dán từ clipboard")

                if isLoadingMeaning || isTranslatingMeaning {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 32, height: 30)
                } else {
                    Button(action: { editMeaning("") }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                            .frame(width: 32, height: 30)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(meaning.isEmpty)
                    .opacity(meaning.isEmpty ? 0.35 : 1)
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
                    editMeaning(TextCaseFormatter.format(meaning, style: style))
                }
                // Cụm nút dịch (2026-12-05): QT theo phạm vi của nghĩa gợi ý (`scopeBookId`, như `refreshSelectionData`),
                // Nhật · Anh, tiện ích dịch — ở mọi chế độ. Danh sách: cụm R | C của nó nằm ở hàng cuối, cạnh nút lưu.
                MeaningTranslateButtonRow(
                    sourceText: saveTargetKey,
                    bookId: scopeBookId,
                    isBusy: $isTranslatingMeaning
                ) { editMeaning($0) }
                if manageBookId != nil {
                    Button(action: openManageDefinitions) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.secondary)
                            .frame(width: 32, height: 30)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Quản lý nghĩa từ")
                }
            }
            .padding(.horizontal, 6)
            .frame(height: 36)
        }
        .definitionCard()
    }

    // MARK: - Hàng chip Nghĩa

    var suggestionChipsView: some View {
        HStack(spacing: 8) {
            Text("Nghĩa")
                .definitionRowLabel()
            // Badge R/C nhô lên trên phải chip — padding âm như panel Dịch để hàng vẫn cao 36.
            MeaningSuggestionChipRow(chips: chips) { editMeaning($0.text) }
                .padding(.top, -ChipCornerBadge.inset)
        }
        .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36, alignment: .leading)
    }

    // MARK: - Dòng trạng thái (giữ chỗ cố định)

    /// Một câu báo, ưu tiên: lỗi của danh sách (đỏ) > cảnh báo ghi đè / đã có (cam) > thông tin (xám). Trước 1.3.1205 mỗi câu một
    /// dòng chèn thêm khi có — màn co giãn theo thao tác.
    var statusLineView: some View {
        let notice = currentNotice
        return HStack(spacing: 5) {
            if let notice {
                Image(systemName: notice.systemImage)
                Text(notice.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .font(.caption)
        .foregroundColor(notice?.color ?? .secondary)
        .frame(maxWidth: .infinity, minHeight: 18, maxHeight: 18, alignment: .leading)
        .padding(.horizontal, 4)
    }

    private var currentNotice: (text: String, systemImage: String, color: Color)? {
        if let error = visibleListErrors.first {
            return (error, "exclamationmark.circle.fill", Color.red)
        }
        if listMode == nil, let action = saveAction, action != .update, targetExistingValue != nil {
            return ("\(saveTargetKey) đã có trong danh sách — nghĩa cũ sẽ bị ghi đè.", "exclamationmark.triangle.fill", Color.orange)
        }
        // Danh sách cho lưu đè (hậu tố / tiền tố lọc name local): khoá đã có ⇒ lưu là cập nhật mục đó.
        if saveAction != nil, let notice = listMode?.existingNotice?(saveTargetKey, listReplacingKey) {
            return (notice, "exclamationmark.triangle.fill", Color.orange)
        }
        if let editing = listMode?.sourceEditingKey {
            // Sửa mục trong cụm nguồn: chọn chữ khác chữ của mục = đổi chữ của mục, không phải thêm mục mới.
            if !saveTargetKey.isEmpty, saveTargetKey != editing {
                return ("Đổi \(editing) thành \(saveTargetKey)", "arrow.left.arrow.right", Color.secondary)
            }
        } else if let newKey = addedKey, !isAddingListEntry {
            return ("Lưu thêm \(newKey), giữ nguyên \(trimmedOriginalKey)", "plus.circle", Color.secondary)
        }
        // Chế độ Thêm của danh sách: chọn một phần chữ gốc ⇒ chỉ phần đó được thêm — báo rõ, không im lặng.
        if isAddingListEntry, !saveTargetKey.isEmpty,
           saveTargetKey != workingKey.trimmingCharacters(in: .whitespacesAndNewlines) {
            return ("Chỉ thêm \(saveTargetKey) (phần đang chọn)", "plus.circle", Color.secondary)
        }
        // Danh sách từ chối khoá đã có (lỗi đỏ ở trên) — câu "ghi đè" chỉ đúng với từ điển.
        if isEditingKey, listMode == nil {
            return ("Đổi thành từ đã có thì nghĩa của từ đó bị ghi đè.", "info.circle", Color.secondary)
        }
        return nil
    }

    // MARK: - Hàng cuối

    /// Cụm R | C của danh sách (`DictEntryEditListMode.caseRowTrailing` — hậu tố / tiền tố riêng truyện) + nút lưu cỡ thường
    /// ôm chữ, mép trên bằng mép trên cụm (`DefinitionFooterBar`, 1.3.1210).
    var footerView: some View {
        DefinitionFooterBar(
            title: isAddingListEntry ? "Thêm" : "Cập nhật",
            isEnabled: !isSaveDisabled,
            action: handleSave
        ) {
            if let trailing = listMode?.caseRowTrailing {
                trailing
            }
        }
    }
}
