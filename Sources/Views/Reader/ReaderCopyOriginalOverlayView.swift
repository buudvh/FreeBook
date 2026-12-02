import SwiftUI

/// Panel **Copy nội dung gốc**: chọn lại cụm chữ trên text **gốc** rồi copy đúng cụm đó.
///
/// Vì sao không copy thẳng từ vùng bôi đen như nút Copy: khi bật dịch, vùng bôi đen nằm trên **bản
/// dịch**, phải map về gốc bằng `ReaderSelectionMapper` — và map có thể lệch khi `translationSpans`
/// rỗng (vùng vừa bị rule rewrite). Cho người dùng thấy từng ký tự gốc và tự nới/thu là cách duy nhất
/// bảo đảm copy đúng chữ họ muốn.
///
/// Không có nút Hủy: **mọi** đường đóng đều copy (chốt của chủ dự án). Panel nằm trong sheet gốc; nút
/// Copy ở đây chỉ gọi `onCommit` để đóng sheet, còn việc copy do `onDismiss` của sheet làm
/// (`commitCopyOriginal()`, đường copy duy nhất), nên kéo xuống hay chạm vùng mờ cũng copy đúng một lần.
///
/// **Bố cục thẻ kiểu panel Dịch** (1.3.1210, anh Bửu duyệt mockup https://claude.ai/artifact/VpsBse6b3q14qwLQRozuDo): header
/// "Copy gốc", thẻ câu gốc + token (`SelectionSentenceCard`), thẻ xem trước (chữ sẽ copy — 2 dòng, chữ to — + hàng "Dịch"
/// bản dịch của cụm + số ký tự), dòng trạng thái nhắc "vuốt xuống / chạm ra ngoài cũng copy", hàng cuối nút "Copy". Bỏ dòng
/// phụ đề dưới tiêu đề. Mọi khối cao cố định.
struct ReaderCopyOriginalOverlayView: View {
    let originalSentence: String
    @Binding var selectedWordOffset: Int
    @Binding var selectedWordLength: Int
    let translationTokens: [TranslationWordToken]

    let onExpandSelectionLeft: () -> Void
    let onShrinkSelectionLeft: () -> Void
    let onShrinkSelectionRight: () -> Void
    let onExpandSelectionRight: () -> Void
    let onUpdateEditorFromSelection: () -> Void
    /// Đóng panel. Host copy ở `onDismiss` của sheet, không ở closure này.
    let onCommit: () -> Void

    private var selectedOriginal: String {
        let ns = originalSentence as NSString
        let range = NSRange(location: selectedWordOffset, length: selectedWordLength)
        guard selectedWordOffset >= 0, selectedWordLength > 0, NSMaxRange(range) <= ns.length else {
            return ""
        }
        return ns.substring(with: range)
    }

    /// Bản dịch của cụm đang chọn = các token phủ lên vùng chọn, nối bằng dấu cách.
    private var selectedTranslation: String {
        translationTokens
            .filter {
                $0.originalOffset < selectedWordOffset + selectedWordLength &&
                    $0.originalOffset + $0.originalLength > selectedWordOffset
            }
            .map(\.translatedText)
            .joined(separator: " ")
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Copy gốc")
                    .font(.system(size: HeaderMetrics.rowTitleFontSize, weight: .bold))
                Spacer()
            }
            .frame(height: 30)

            SelectionSentenceCard(
                originalSentence: originalSentence,
                selectedWordOffset: $selectedWordOffset,
                selectedWordLength: $selectedWordLength,
                translationTokens: translationTokens,
                onExpandSelectionLeft: onExpandSelectionLeft,
                onShrinkSelectionLeft: onShrinkSelectionLeft,
                onShrinkSelectionRight: onShrinkSelectionRight,
                onExpandSelectionRight: onExpandSelectionRight,
                onSelectionChanged: onUpdateEditorFromSelection
            )

            previewCard

            DefinitionStatusLine(text: "Vuốt xuống / chạm ra ngoài cũng copy đúng cụm này")

            DefinitionFooterBar(title: "Copy", glyph: .copy, isEnabled: !selectedOriginal.isEmpty, action: onCommit)
        }
        // Nền panel luôn xám đậm (`ReaderView+SelectionSheets`) ⇒ màu hệ thống theo tông tối, như panel Dịch.
        .environment(\.colorScheme, .dark)
        // Lề ngang do nơi trình bày (đệm 16); khoảng trên chỉ chừa thanh kéo của sheet.
        .padding(.top, 14)
    }

    /// Chữ sẽ copy (2 dòng giữ chỗ, chữ to) + hàng "Dịch" của cụm + số ký tự.
    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(selectedOriginal.isEmpty ? "Chưa chọn chữ nào" : selectedOriginal)
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(selectedOriginal.isEmpty ? .secondary : .primary)
                .lineLimit(2, reservesSpace: true)
                .truncationMode(.middle)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)

            Divider()
                .padding(.leading, 11)

            HStack(spacing: 6) {
                Text("Dịch")
                    .definitionRowLabel()
                Text(selectedTranslation.isEmpty ? "—" : selectedTranslation)
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.85))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4)
                Text("\(selectedOriginal.count) ký tự")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 11)
            .frame(height: 34)
        }
        .definitionCard()
    }
}
