import SwiftUI
import UIKit

/// Các mảnh của màn Sửa từ VP/Name dùng chung hình dạng với panel Dịch của Reader (`ReaderDefinitionOverlayView`): header
/// (badge · bút chì · ⧉ chép · menu Tra), hàng chữ gốc, hàng token đã dịch, dán / quản lý nghĩa, tra cứu. Bố cục thẻ của
/// màn (1.3.1205) ở `DictEntryEditSheet+Layout.swift`.
///
/// Thành viên là `internal` vì `private` của Swift chỉ có hiệu lực trong một file.
extension DictEntryEditSheet {

    // MARK: - Header

    var dictBadgeText: String {
        if let badgeText { return badgeText }
        let typeLabel = dictType == .names ? "Name" : "VP"
        let scopeLabel = scopeBookId == nil ? "Chung" : "Riêng truyện"
        return "\(typeLabel) · \(scopeLabel)"
    }

    /// Badge loại · phạm vi (chỉ đọc) + bút chì gõ lại từ gốc + ⧉ chép chữ gốc đang chọn + menu Tra (1.3.1205 — thay dải
    /// công cụ tra cứu cuối màn). Hàng chật ⇒ badge cắt đuôi (tiêu đề ưu tiên hơn — `GlassSheetTitleBar`). **Đừng** hạ
    /// `layoutPriority` của badge xuống dưới 0: `Spacer` của thanh tiêu đề (ưu tiên 0) sẽ lấy hết chỗ trước, badge chỉ còn
    /// "…" (1.3.1205 bị đúng lỗi này, anh Bửu: "có dấu ... gì rất lạ").
    var headerTrailingView: some View {
        HStack(spacing: 4) {
            Text(dictBadgeText)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.secondary)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.secondary.opacity(0.15), in: Capsule())
                .accessibilityLabel(badgeText ?? "Từ điển \(dictType.displayName), \(scopeBookId == nil ? "chung" : "riêng của truyện")")

            Button(action: toggleKeyEditing) {
                Image(systemName: isEditingKey ? "pencil.circle.fill" : "pencil")
                    .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                    .frame(width: 32, height: HeaderMetrics.iconFrameHeight)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(isEditingKey ? "Xong sửa từ gốc" : "Sửa từ gốc")

            DefinitionHeaderActions(
                copyText: saveTargetKey,
                engines: searchEngines,
                onLookup: performQuickLookup,
                onEditEngines: { showingSearchEngineConfig = true }
            )
        }
    }

    func toggleKeyEditing() {
        isEditingKey.toggle()
        guard isEditingKey else {
            isKeyFieldFocused = false
            return
        }
        // Ô nhập vừa thay hàng chữ gốc ở lượt vẽ này — đặt focus ở lượt sau.
        DispatchQueue.main.async { isKeyFieldFocused = true }
    }

    // MARK: - Hàng chữ gốc

    /// Từng chữ trọn của từ gốc (`ComposedTextSelection`, như hàng chữ gốc của Reader — chữ ngoài BMP là một ô); chạm
    /// một chữ = chọn đúng chữ đó.
    var originalCharactersView: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) { DictEntryEditAffixUnderline.Reader { affix in
                HStack(spacing: 2) {
                    ForEach(ComposedTextSelection.cells(in: displayKey)) { cell in
                        let isSelected = cell.overlaps(NSRange(location: selectionOffset, length: selectionLength))
                        // Tiền tố / hậu tố đang áp (lọc name local): gạch chân màu nhấn thay gạch chân của vùng chọn.
                        let isAffix = affix?.covers(cell.range, in: displayKey) == true
                        Text(cell.text)
                            .font(.system(size: 17))
                            .bold(isSelected)
                            .underline(isSelected || isAffix, color: .accentColor)
                            .foregroundColor(isSelected ? .primary : Color.primary.opacity(0.45))
                            .id("orig-\(cell.id)")
                            .onTapGesture { select(offset: cell.range.location, length: cell.range.length) }
                    }
                }
            } }
            .onChange(of: selectionOffset) { _, _ in
                withAnimation { proxy.scrollTo("orig-\(selectionOffset)", anchor: .center) }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    withAnimation { proxy.scrollTo("orig-\(selectionOffset)", anchor: .center) }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Hàng token đã dịch

    func tokenOverlapsSelection(_ token: TranslationWordToken) -> Bool {
        token.originalOffset < selectionOffset + selectionLength
            && token.originalOffset + token.originalLength > selectionOffset
    }

    var translatedTokensRowView: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) { DictEntryEditAffixUnderline.Reader { affix in
                HStack(spacing: 2) {
                    ForEach(tokens) { token in
                        let isSelected = tokenOverlapsSelection(token)
                        let isAffix = affix?.covers(
                            NSRange(location: token.originalOffset, length: token.originalLength), in: displayKey
                        ) == true
                        Text(token.translatedText)
                            .font(.system(size: 13))
                            .bold(isSelected)
                            .underline(isAffix, color: .accentColor)
                            .foregroundColor(isSelected ? .primary : Color.primary.opacity(0.5))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(isSelected ? Color.accentColor.opacity(0.25) : Color.clear)
                            .cornerRadius(5)
                            .id("trans-\(token.id)")
                            .onTapGesture { select(offset: token.originalOffset, length: token.originalLength) }
                    }
                }
            } }
            .onChange(of: selectionOffset) { _, _ in scrollToSelectedToken(proxy: proxy) }
            .onChange(of: tokens.map(\.id)) { _, _ in scrollToSelectedToken(proxy: proxy) }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { scrollToSelectedToken(proxy: proxy) }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 24, maxHeight: 24, alignment: .leading)
    }

    func scrollToSelectedToken(proxy: ScrollViewProxy) {
        guard let token = tokens.first(where: { tokenOverlapsSelection($0) }) else { return }
        withAnimation { proxy.scrollTo("trans-\(token.id)", anchor: .center) }
    }

    // MARK: - Dán, quản lý nghĩa

    /// Màn quản lý nghĩa (⚙) cần một truyện cho hai nhóm "(Riêng)" ⇒ không có truyện thì ẩn nút.
    var manageBookId: String? {
        guard let chipBookId, !chipBookId.isEmpty else { return nil }
        return chipBookId
    }

    func pasteFromClipboard() {
        guard let pasted = UIPasteboard.general.string,
              !pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            ToastManager.shared.show(message: "Không có nội dung trong clipboard", type: .info)
            return
        }
        editMeaning(pasted.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: ""))
    }

    /// Tra lại `matches` ngay lúc mở (đồng bộ, vài lượt `findLongestMatch`): màn quản lý ghi nghĩa theo đúng từ và
    /// danh sách nó nhận, nên không được dùng kết quả của vùng chọn trước còn đang tra dở.
    func openManageDefinitions() {
        guard let book = manageBookId else { return }
        let word = saveTargetKey
        guard !word.isEmpty else { return }
        manageWord = word
        dictionaryMatches = ReaderView.dictionaryMatches(for: word, bookId: book)
        showingManageDefinitions = true
    }

    var manageDefinitionsSheet: some View {
        ManageDefinitionsView(
            word: manageWord,
            bookId: manageBookId ?? "",
            matches: $dictionaryMatches,
            onChanged: definitionsDidChange
        )
    }

    /// Màn ⚙ đã ghi đĩa: tra lại chip/token, báo danh sách nạp lại. Ô nghĩa giữ nguyên chữ đang có.
    func definitionsDidChange() {
        refreshSelectionData(needsMeaning: false)
        refreshTokens()
        onDefinitionsChanged()
    }

    /// Cụm sẽ được thêm thành mục mới (vùng chọn là một phần); `nil` ở hai cách lưu còn lại.
    var addedKey: String? {
        guard case .addNew(let newKey)? = saveAction else { return nil }
        return newKey
    }

    // MARK: - Tra cứu

    /// Tra cụm đang chọn (chữ gốc) — cùng luật dựng URL với Reader, mở trình duyệt trong cover gắn trong sheet này.
    func performQuickLookup(_ engine: SearchEngine) {
        guard let url = DictEntryEditLookup.lookupURLString(engine: engine, query: saveTargetKey) else { return }
        lookupRoute = ReaderLookupRoute(urlString: url)
    }
}
