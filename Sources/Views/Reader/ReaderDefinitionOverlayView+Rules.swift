import SwiftUI

/// **Thẻ Rule** của panel Dịch (Check rule gộp vào panel ở 1.3.334; một thẻ cao cố định từ 1.3.1205, mockup
/// https://claude.ai/artifact/UfYyo4ohGyp4dYYSQxNewb): hàng trên **dòng nghĩa rule chỉ đọc** của chip đang chọn (kiểu A,
/// 1.3.1208: chữ rule sinh ra đầu dòng, cuối dòng ô phạm vi R / C / T + "áp dụng" / "thua #N" / "tắt") — luôn có mặt, chỉ
/// thay chữ tại chỗ; hàng dưới "Rule" + dải chip rule (mỗi chip "#dòng mẫu" — anh Bửu chọn kiểu "#12 nhỏ") + nút ⊕ thêm
/// rule. Hai hàng đổi chỗ và "+ Rule" thành icon ⊕ ở mockup https://claude.ai/artifact/24mDqWGaNdV3azNwJ2DYFX (2026-12-05,
/// anh Bửu: "Đảo vị trí của nghĩa rule và chip rule", "Nút thêm rule đổi thành icon và bỏ chữ + rule đi").
///
/// Vì sao nghĩa rule là một dòng riêng chứ không dùng ô nghĩa dịch: hai thứ trả lời hai câu hỏi khác nhau — ô nghĩa dịch
/// là chỗ người dùng **gõ** định nghĩa để lưu, dòng nghĩa rule chỉ **hiện** chuỗi mà rule sinh ra. Nhồi vào cùng một ô là
/// mỗi lần bấm chip lại xoá chữ người dùng đang gõ.
extension ReaderDefinitionOverlayView {

    /// Rule đang chọn; chưa chọn gì thì lấy rule đầu dải để dòng nghĩa không trống trơn.
    internal var focusedRuleTrace: QuickTranslationRuleTrace? {
        if let focusedRuleTraceID, let match = ruleTraces.first(where: { $0.id == focusedRuleTraceID }) {
            return match
        }
        return ruleTraces.first
    }

    /// Cụm mà rule đang chọn áp vào, để hàng câu gốc tô một lớp riêng — **không** đụng vùng chọn của
    /// người dùng. Đây là điểm khác duy nhất so với màn Check rule cũ (ở đó bấm chip là snap vùng chọn).
    internal var focusedRuleRange: NSRange? {
        guard let trace = focusedRuleTrace, trace.sourceRange.length > 0 else { return nil }
        return trace.sourceRange
    }

    // MARK: - Thẻ Rule

    internal var ruleCardView: some View {
        VStack(spacing: 4) {
            ruleMeaningLineView
                .frame(height: 28)
            Divider()
            HStack(spacing: 8) {
                Text("Rule")
                    .definitionRowLabel()
                ruleChipsView
                addRuleButton
            }
            .frame(height: 30)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .definitionCard()
    }

    @ViewBuilder
    private var ruleChipsView: some View {
        if ruleTraces.isEmpty {
            Text("Không rule nào chạm cụm này")
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(ruleTraces) { trace in
                        ReaderRuleTraceChip(
                            trace: trace,
                            isSelected: focusedRuleTrace?.id == trace.id,
                            onTap: {
                                focusedRuleTraceID = trace.id
                                if trace.sourceRange.length > 0 {
                                    selectedWordOffset = trace.sourceRange.location
                                    selectedWordLength = trace.sourceRange.length
                                    onUpdateEditorFromSelection()
                                }
                                ruleScrollTrigger += 1
                            },
                            onLongPress: {
                                ruleActionTarget = trace
                                showingRuleActions = true
                            }
                        )
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// ⊕ — dấu cộng trong vòng tròn 26 viền mảnh, vùng chạm 32 × 30.
    private var addRuleButton: some View {
        Button(action: onAddRule) {
            Image(systemName: "plus")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.primary)
                .frame(width: 26, height: 26)
                .overlay(Circle().stroke(Color.primary.opacity(0.25), lineWidth: 1))
                .frame(width: 32, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Thêm rule cho cụm đang chọn")
    }

    // MARK: - Dòng nghĩa rule (chỉ đọc)

    @ViewBuilder
    private var ruleMeaningLineView: some View {
        if let notice = ruleNoticeText {
            // Câu báo dài ⇒ kéo ngang để đọc hết, không cắt đuôi.
            ScrollView(.horizontal, showsIndicators: false) {
                Text(notice)
                    .font(.caption)
                    .foregroundColor(.orange)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if let trace = focusedRuleTrace {
            // Kiểu A (1.3.1208, anh Bửu chọn ở mockup https://claude.ai/artifact/82tQJqqezsjdkgkodFJ3mW — "mockup lại hàng
            // hiện nghĩa của rule cho gọn"): nghĩa rule đầu dòng, to nhất; cuối dòng ô phạm vi R / C / T + trạng thái ngắn
            // (áp dụng / thua #N / tắt). Số dòng đã có trên chip ("#496") nên không nhắc lại; trước đó đầu dòng là chuỗi dài
            // "dòng 496 · chung · đang áp dụng" đẩy nghĩa rule sang phải.
            HStack(spacing: 6) {
                // Nghĩa rule dài ⇒ kéo ngang để xem phần bị khuất; vẫn bôi chọn được.
                ScrollView(.horizontal, showsIndicators: false) {
                    Text(trace.rendered.isEmpty ? "(rule này không sinh chữ nào ở đây)" : trace.rendered)
                        .font(.subheadline)
                        .foregroundColor(trace.status == .applied ? .primary : .secondary)
                        .strikethrough(trace.status.isDisabled, color: .secondary)
                        .textSelection(.enabled)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(ReaderRuleChipStyle.scopeLetter(trace.scope))
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(width: 16, height: 16)
                    .background(ReaderRuleChipStyle.scopeColor(trace.scope), in: RoundedRectangle(cornerRadius: 5))

                Text(ReaderRuleChipStyle.shortLabel(for: trace.status))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(ReaderRuleChipStyle.statusColor(for: trace.status))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                "Nghĩa rule \(trace.rendered), \(trace.scope.longLabel.lowercased()), \(ReaderRuleChipStyle.label(for: trace.status))"
            )
        } else {
            Text("Nghĩa rule hiện ở đây khi có rule")
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var ruleNoticeText: String? {
        if isLoadingRules { return "Đang cập nhật rule cho đoạn này…" }
        if !hasAnyRuleSet {
            return "Máy chưa có bộ rule nào. Tải hoặc nhập ở Cài đặt → Cài đặt dịch thuật → bật Áp dụng rule dịch → Quản lý rule dịch."
        }
        if !isRuleFeatureEnabled {
            return "Công tắc rule dịch đang TẮT trong Cài đặt — dải rule bên trên chỉ là mô phỏng."
        }
        return nil
    }

    // MARK: - Popup thao tác trên một rule

    /// Ba mức phạm vi tắt/bật giữ nguyên như màn Check rule cũ: rule riêng chỉ tắt được cho truyện này,
    /// rule chung / rule tên chương tắt được cho truyện này **hoặc** cho mọi truyện (ở file tắt của chính bộ
    /// đó). Chuyển: mỗi phạm vi đích một nút (`confirmationDialog` không lồng được `Menu`).
    @ViewBuilder
    internal func ruleActionButtons(for trace: QuickTranslationRuleTrace) -> some View {
        let bookScope = QuickTranslationRuleScope.book(bookId)
        let disabledForBook = QuickTranslationRuleDisableStore.shared.isDisabled(pattern: trace.pattern, in: bookScope)

        Button("Sửa rule") {
            onRuleAction(trace, .edit)
        }

        if !bookId.isEmpty {
            Button(disabledForBook ? "Bật cho truyện này" : "Tắt cho truyện này") {
                onRuleAction(trace, .setDisabled(!disabledForBook, bookScope))
            }
        }

        if trace.scope.bookId == nil {
            let sharedScope = trace.scope
            let disabledEverywhere = QuickTranslationRuleDisableStore.shared.isDisabled(pattern: trace.pattern, in: sharedScope)
            let suffix = sharedScope.isChapterTitle ? " (bộ tên chương)" : ""
            Button(disabledEverywhere ? "Bật cho mọi truyện\(suffix)" : "Tắt cho mọi truyện\(suffix)") {
                onRuleAction(trace, .setDisabled(!disabledEverywhere, sharedScope))
            }
        }

        ForEach(QuickTranslationRuleTransfer.transferTargets(of: trace.scope, contextBookId: bookId), id: \.self) { destination in
            Button("Chuyển sang \(destination.longLabel.lowercased())") {
                onRuleAction(trace, .moveScope(destination))
            }
        }

        Button("Xoá rule khỏi \(trace.scope.longLabel.lowercased())", role: .destructive) {
            onRuleAction(trace, .delete)
        }

        Button("Hủy", role: .cancel) {}
    }
}
