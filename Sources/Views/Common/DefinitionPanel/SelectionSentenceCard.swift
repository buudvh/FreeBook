import SwiftUI

/// Thẻ **câu gốc + token** của panel bôi đen Xoá từ rác (1.3.1210; panel Copy gốc dùng chung tới khi bỏ ở 1.3.1212, anh Bửu duyệt mockup
/// https://claude.ai/artifact/VpsBse6b3q14qwLQRozuDo: "thẻ câu gốc + token giống hệt Dịch") — cùng khung với thẻ của panel
/// Dịch (`ReaderDefinitionOverlayView.originalCardView`): viên ‹ › hai đầu (`SelectionChevronPill`), hàng chữ gốc mỗi ô một
/// chữ trọn (`ComposedTextSelection`, 1.3.1080), vạch ngăn, hàng token bản dịch cao 24. Cao cố định 30 + 5 + 24.
///
/// `struckRanges` (UTF-16 trên `originalSentence`) = chữ bị gạch đỏ ngay trong câu — Xoá từ rác dùng cho chỗ khớp mẫu.
/// Nền panel luôn tối (`ReaderView+SelectionSheets`) ⇒ chữ trắng như panel Dịch.
struct SelectionSentenceCard: View {
    let originalSentence: String
    @Binding var selectedWordOffset: Int
    @Binding var selectedWordLength: Int
    let translationTokens: [TranslationWordToken]
    var struckRanges: [NSRange] = []
    let onExpandSelectionLeft: () -> Void
    let onShrinkSelectionLeft: () -> Void
    let onShrinkSelectionRight: () -> Void
    let onExpandSelectionRight: () -> Void
    /// Chạm chữ / token đổi vùng chọn ⇒ chỗ gọi cập nhật ô nhập theo vùng mới.
    let onSelectionChanged: () -> Void

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 6) {
                SelectionChevronPill(
                    leftLabel: "Mở rộng sang trái", left: onExpandSelectionLeft,
                    rightLabel: "Thu hẹp bên trái", right: onShrinkSelectionLeft
                )
                sentenceRow
                SelectionChevronPill(
                    leftLabel: "Thu hẹp bên phải", left: onShrinkSelectionRight,
                    rightLabel: "Mở rộng sang phải", right: onExpandSelectionRight
                )
            }
            .frame(height: 30)
            Divider()
            tokenRow
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .definitionCard()
    }

    private var selection: NSRange {
        NSRange(location: selectedWordOffset, length: selectedWordLength)
    }

    private var sentenceRow: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(ComposedTextSelection.cells(in: originalSentence)) { cell in
                        let index = cell.range.location
                        let isSelected = cell.overlaps(selection)
                        let isStruck = struckRanges.contains(where: cell.overlaps)
                        Text(cell.text)
                            .font(.system(size: 17))
                            .bold(isSelected)
                            .underline(isSelected && !isStruck, color: .accentColor)
                            .strikethrough(isStruck, color: .red)
                            .foregroundColor(isStruck ? .red : (isSelected ? .white : Color.white.opacity(0.45)))
                            .id("sel-orig-\(index)")
                            .onTapGesture {
                                selectedWordOffset = index
                                selectedWordLength = cell.range.length
                                onSelectionChanged()
                            }
                    }
                }
            }
            .onChange(of: selectedWordOffset) { _, _ in
                withAnimation { proxy.scrollTo("sel-orig-\(selectedWordOffset)", anchor: .center) }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    withAnimation { proxy.scrollTo("sel-orig-\(selectedWordOffset)", anchor: .center) }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func isTokenSelected(_ token: TranslationWordToken) -> Bool {
        token.originalOffset < selectedWordOffset + selectedWordLength &&
            token.originalOffset + token.originalLength > selectedWordOffset
    }

    private var tokenRow: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(translationTokens) { token in
                        let isSelected = isTokenSelected(token)
                        Text(token.translatedText)
                            .font(.system(size: 13))
                            .bold(isSelected)
                            .foregroundColor(isSelected ? .white : Color.white.opacity(0.5))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(isSelected ? Color.accentColor.opacity(0.25) : Color.clear)
                            .cornerRadius(5)
                            .id("sel-trans-\(token.id)")
                            .onTapGesture {
                                selectedWordOffset = token.originalOffset
                                selectedWordLength = token.originalLength
                                onSelectionChanged()
                            }
                    }
                }
            }
            .onChange(of: selectedWordOffset) { _, _ in scrollToSelectedToken(proxy) }
            .onChange(of: selectedWordLength) { _, _ in scrollToSelectedToken(proxy) }
            .onChange(of: translationTokens.map(\.id)) { _, _ in scrollToSelectedToken(proxy) }
            .onAppear {
                scrollToSelectedToken(proxy, animated: false)
                // Token có thể về sau khi mở (dịch nền) — cuộn lại thêm hai nhịp như panel Dịch.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { scrollToSelectedToken(proxy) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { scrollToSelectedToken(proxy) }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 24, maxHeight: 24, alignment: .leading)
    }

    private func scrollToSelectedToken(_ proxy: ScrollViewProxy, animated: Bool = true) {
        guard let token = translationTokens.first(where: isTokenSelected) else { return }
        if animated {
            withAnimation { proxy.scrollTo("sel-trans-\(token.id)", anchor: .center) }
        } else {
            proxy.scrollTo("sel-trans-\(token.id)", anchor: .center)
        }
    }
}
