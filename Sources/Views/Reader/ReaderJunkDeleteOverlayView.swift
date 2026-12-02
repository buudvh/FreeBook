import SwiftUI

/// Panel bôi đen **Xoá từ rác** của Reader: chọn cụm chữ gốc rồi thêm thành mẫu lọc rác (`JunkFilterManager.addRule`,
/// chuỗi thường — xoá khỏi chữ chương trước khi chuẩn hoá, mọi truyện).
///
/// **Bố cục thẻ kiểu panel Dịch** (1.3.1210, anh Bửu duyệt mockup https://claude.ai/artifact/VpsBse6b3q14qwLQRozuDo): header
/// "Xoá từ rác" + ⧉ chép chữ gốc đang chọn, thẻ câu gốc + token (`SelectionSentenceCard`, chữ khớp mẫu gạch đỏ ngay trong
/// câu), thẻ "Mẫu xoá" (ô nhập + dán / xoá luôn có mặt, hàng "Còn lại" = câu sau khi xoá + số chỗ khớp), **dòng trạng thái
/// giữ chỗ**, hàng cuối nút "Xoá" đỏ. Bỏ dòng phụ đề dưới tiêu đề và nút "Huỷ" — vuốt xuống / chạm vùng mờ là đóng như
/// mọi sheet. Mọi khối cao cố định (luật thiết kế (1) ở `ui-conventions.md`).
struct ReaderJunkDeleteOverlayView: View {
    @Binding var isPresented: Bool
    let originalSentence: String
    @Binding var selectedWordOffset: Int
    @Binding var selectedWordLength: Int
    let translationTokens: [TranslationWordToken]
    @Binding var junkPatternInput: String

    let onExpandSelectionLeft: () -> Void
    let onShrinkSelectionLeft: () -> Void
    let onShrinkSelectionRight: () -> Void
    let onExpandSelectionRight: () -> Void
    let onUpdateEditorFromSelection: () -> Void
    let onConfirmDelete: (String) -> Void

    private var trimmedPattern: String {
        junkPatternInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Chỗ khớp mẫu trong câu — tìm chuỗi thường, options `[]` như `JunkFilterManager` (so tương đương chính tắc).
    private var matchRanges: [NSRange] {
        let pattern = trimmedPattern
        guard !pattern.isEmpty else { return [] }
        let sentence = originalSentence as NSString
        var result: [NSRange] = []
        var searchStart = 0
        while searchStart < sentence.length {
            let found = sentence.range(
                of: pattern,
                options: [],
                range: NSRange(location: searchStart, length: sentence.length - searchStart)
            )
            guard found.location != NSNotFound, found.length > 0 else { break }
            result.append(found)
            searchStart = NSMaxRange(found)
        }
        return result
    }

    private var selectedOriginal: String {
        let sentence = originalSentence as NSString
        let range = NSRange(location: selectedWordOffset, length: selectedWordLength)
        guard selectedWordOffset >= 0, selectedWordLength > 0, NSMaxRange(range) <= sentence.length else { return "" }
        return sentence.substring(with: range)
    }

    var body: some View {
        let matches = matchRanges
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("Xoá từ rác")
                    .font(.system(size: HeaderMetrics.rowTitleFontSize, weight: .bold))
                Spacer(minLength: 8)
                DefinitionCopyButton(text: selectedOriginal)
            }
            .frame(height: 30)

            SelectionSentenceCard(
                originalSentence: originalSentence,
                selectedWordOffset: $selectedWordOffset,
                selectedWordLength: $selectedWordLength,
                translationTokens: translationTokens,
                struckRanges: matches,
                onExpandSelectionLeft: onExpandSelectionLeft,
                onShrinkSelectionLeft: onShrinkSelectionLeft,
                onShrinkSelectionRight: onShrinkSelectionRight,
                onExpandSelectionRight: onExpandSelectionRight,
                onSelectionChanged: onUpdateEditorFromSelection
            )

            patternCard(matches: matches)

            DefinitionStatusLine(
                text: statusText(matchCount: matches.count),
                tone: !trimmedPattern.isEmpty && matches.isEmpty ? .warning : .info
            )

            DefinitionFooterBar(title: "Xoá", systemImage: "trash", tint: .red, isEnabled: !trimmedPattern.isEmpty) {
                let pattern = trimmedPattern
                guard !pattern.isEmpty else { return }
                isPresented = false
                onConfirmDelete(pattern)
            }
        }
        // Nền panel luôn xám đậm (`ReaderView+SelectionSheets`) ⇒ màu hệ thống theo tông tối, như panel Dịch.
        .environment(\.colorScheme, .dark)
        // Lề ngang do nơi trình bày (`ReaderView+SelectionSheets` đệm 16) — panel không tự đệm thêm (trước 1.3.1210 cộng
        // thêm lề 16 / 20 của riêng panel như panel Dịch trước 1.3.1206). Khoảng trên chỉ chừa thanh kéo của sheet.
        .padding(.top, 14)
        // Nền trong suốt (màu là của sheet) nhưng vẫn nhận chạm để tắt bàn phím.
        .background(Color.clear.contentShape(Rectangle()).onTapGesture { KeyboardDismissPreference.dismissOnTapOutsideIfEnabled() })
    }

    // MARK: - Thẻ Mẫu xoá

    private func patternCard(matches: [NSRange]) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 2) {
                Text("Mẫu xoá")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 48, alignment: .leading)
                TextField("Nhập chữ muốn xoá…", text: $junkPatternInput)
                    .font(.system(size: 17))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                iconButton("Dán từ clipboard", action: paste) {
                    AppGlyph.paste.image(size: 17)
                }
                iconButton("Xoá ô", isDisabled: junkPatternInput.isEmpty, action: { junkPatternInput = "" }) {
                    Image(systemName: "xmark.circle.fill")
                }
            }
            .padding(.leading, 11)
            .padding(.trailing, 4)
            .frame(height: 44)

            Divider()
                .padding(.leading, 11)

            HStack(spacing: 6) {
                Text("Còn lại")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 48, alignment: .leading)
                Text(remainingSentence(removing: matches))
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.85))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 4)
                Text(matchLabel(count: matches.count))
                    .font(.caption2)
                    .foregroundColor(matches.isEmpty && !trimmedPattern.isEmpty ? .orange : .secondary)
            }
            .padding(.horizontal, 11)
            .frame(height: 34)
        }
        .definitionCard()
    }

    /// Câu sau khi bỏ mọi chỗ khớp (từ cuối lên để chỉ số phía trước không lệch).
    private func remainingSentence(removing matches: [NSRange]) -> String {
        let result = NSMutableString(string: originalSentence)
        for range in matches.reversed() {
            result.deleteCharacters(in: range)
        }
        return result as String
    }

    private func matchLabel(count: Int) -> String {
        guard !trimmedPattern.isEmpty else { return "" }
        return count > 0 ? "\(count) chỗ khớp" : "không khớp"
    }

    private func statusText(matchCount: Int) -> String {
        if trimmedPattern.isEmpty { return "Nhập hoặc chọn chữ muốn xoá" }
        if matchCount == 0 { return "Mẫu không có trong câu này — vẫn lưu được" }
        return "Mẫu bị xoá khỏi chữ chương trước khi chuẩn hoá · áp cho mọi truyện"
    }

    private func paste() {
        guard let pasted = UIPasteboard.general.string,
              !pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            ToastManager.shared.show(message: "Không có nội dung trong clipboard", type: .info)
            return
        }
        junkPatternInput = pasted.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
    }

    private func iconButton<Icon: View>(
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
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.35 : 1)
        .accessibilityLabel(accessibility)
    }
}
