import SwiftUI

/// Bôi đen trong bài diễn đàn / bài báo (1.3.1286): bong bóng một hàng Copy · Dịch · Tìm (`ForumNewsSelectionMenu`). Khối
/// chữ báo vùng chọn lên `textSelection` (gắn vào môi trường của nội dung ở `ForumNewsReaderScreen`).
extension ForumNewsReaderScreen {
    typealias TextSelection = RichTextSelectionController.Selection

    var selectionMenu: some View {
        ForumNewsSelectionMenu(
            controller: textSelection,
            onCopy: copySelection,
            onTranslate: openDefinitionPanel,
            onSearch: searchSelection
        )
    }

    /// Chép đúng chữ đang bôi đen (bản dịch khi đang dịch), như ô Copy của Reader.
    private func copySelection(_ selection: TextSelection) {
        let text = selection.selectedText
        guard !text.isEmpty else { return }
        ClipboardCopier.copy(text, message: "Đã sao chép: \"\(text)\"")
    }

    /// Panel Dịch của Reader (`ComicDefinitionSheet`): câu gốc = chữ Trung của khối, vùng chọn ánh xạ về câu gốc. Lưu VP /
    /// Name ⇒ từ điển đổi ⇒ bài dịch lại (`ForumNewsTextTranslator.sync`); đóng panel cũng đồng bộ lại cho chắc.
    private func openDefinitionPanel(_ selection: TextSelection) {
        guard let translator else { return }
        guard let request = translator.definitionRequest(for: selection) else {
            ToastManager.shared.show(message: "Đoạn này không có chữ Trung để dịch", recordsInInbox: false)
            return
        }
        definitionRequest = request
    }

    /// Tra Google đúng chữ đang bôi đen (như ô Tìm của Reader) trong trình duyệt của màn (`openURL`).
    private func searchSelection(_ selection: TextSelection) {
        let word = selection.selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return }
        var components = URLComponents(string: "https://www.google.com/search")
        components?.queryItems = [URLQueryItem(name: "q", value: word)]
        guard let url = components?.url else { return }
        openURL(url.absoluteString)
    }
}
