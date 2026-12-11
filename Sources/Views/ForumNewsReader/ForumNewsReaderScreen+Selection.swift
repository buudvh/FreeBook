import SwiftUI

/// Bôi đen trong bài diễn đàn / bài báo (1.3.1286): bong bóng một hàng Nghe | Phiên âm · Copy · Dịch · Thay thế · Tìm
/// (`ForumNewsSelectionMenu`, 1.3.1291). Khối chữ báo vùng chọn lên `textSelection` (gắn vào môi trường của nội dung ở
/// `ForumNewsReaderScreen`).
extension ForumNewsReaderScreen {
    typealias TextSelection = RichTextSelectionController.Selection

    var selectionMenu: some View {
        ForumNewsSelectionMenu(
            controller: textSelection,
            onSpeak: listenFromSelection,
            onPhoneme: { selection in
                selectionSheetText = selection.selectedText
                showingPhonemeSheet = true
            },
            onCopy: copySelection,
            onTranslate: openDefinitionPanel,
            onReplace: { selection in
                selectionSheetText = selection.selectedText
                showingReplacementSheet = true
            },
            onSearch: searchSelection
        )
    }

    /// Thêm từ phiên âm (mọi từ điển phiên âm, chọn nhiều lúc Lưu) / Thêm thay thế TTS (Riêng truyện này / Chung) — đúng
    /// hai sheet của Reader (`ReaderView.readerPresentationNavigationLayer`), chữ ban đầu = chữ đang bôi đen.
    func withSelectionSheets<Content: View>(_ content: Content) -> some View {
        content
            .glassPremeasuredSheet(isPresented: $showingPhonemeSheet, key: "Thêm từ TTS") {
                AddWordSheet(initialKey: selectionSheetText, showSuggestions: true, target: .chooseAtSave) { key, val, targets in
                    Task {
                        let result = await PhoneticDictionaryWriter.write(key: key, value: val, targets: targets)
                        if result.wroteNghiTTS { await TextPreprocessor.shared.loadResources() }
                        ToastManager.shared.show(message: result.message(for: key), type: result.isSuccess ? .success : .error)
                    }
                }
            }
            .glassPremeasuredSheet(isPresented: $showingReplacementSheet, key: "Thêm thay thế TTS") {
                AddTTSReplacementSheet(
                    initialPattern: selectionSheetText,
                    existingRules: TTSReplacementManager.shared.rules,
                    bookRules: TTSReplacementManager.shared.rules(bookId: bookId),
                    bookId: bookId,
                    onSave: addTTSReplacement
                )
            }
    }

    /// Như `ReaderView.handleAddTTSReplacement`.
    private func addTTSReplacement(pattern: String, replacement: String, isEnabled: Bool, scope: TTSReplacementScope) {
        let rule = TTSReplacementRule(pattern: pattern, replacement: replacement, isEnabled: isEnabled)
        let target: String?
        let layerName: String
        switch scope {
        case .book(let id):
            target = id
            layerName = "riêng của truyện"
        case .global:
            target = nil
            layerName = "chung"
        }
        let result = TTSReplacementManager.shared.addRule(rule, bookId: target)
        let action = result == .replaced ? "Đã cập nhật" : "Đã thêm"
        let statusSuffix = isEnabled ? "" : " (Đã tắt)"
        ToastManager.shared.show(
            message: "\(action) thay thế TTS (\(layerName)): '\(pattern)' → '\(replacement)'\(statusSuffix)",
            type: .success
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
