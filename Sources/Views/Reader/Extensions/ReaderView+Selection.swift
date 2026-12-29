import SwiftUI

/// Khối "biên tập vùng chọn" của Reader: nới/thu vùng bôi đen, đồng bộ editor từ vùng chọn, tra
/// nhiều tầng từ điển cho một từ, và mở công cụ tra cứu ngoài.
///
/// Tách khỏi `ReaderView.swift` vì (a) file đó đã vượt baseline dòng của
/// `Scripts/check_architecture.py` nên chỉ được giảm, và (b) đây đúng là khối mà **ba** panel dùng
/// chung: màn Dịch, panel Xoá từ rác, panel Copy nội dung gốc và màn Check rule. Mọi panel đều đọc
/// `originalSentence` + `selectedWordOffset/Length` rồi gọi `updateEditorFromSelection()`.
///
/// Bất biến giữ nguyên khi di chuyển: `selectedWordOffset/Length` là **NSRange UTF-16 trên
/// `originalSentence`** (text gốc của đoạn), không phải trên chuỗi đang hiển thị.
extension ReaderView {

    // MARK: - Chuyển đổi thuần

    func getHanViet(for word: String) -> String {
        ReaderSelectionCoordinator.shared.getHanViet(for: word)
    }

    func formatMeaning(_ input: String, style: String) -> String {
        ReaderSelectionCoordinator.shared.formatMeaning(input, style: style)
    }

    // MARK: - Nới / thu vùng chọn

    /// Nhích theo **trọn chữ** (`ComposedTextSelection`, 1.3.1080): chữ ngoài BMP dài 2 đơn vị UTF-16 không bị cắt đôi.
    func expandSelectionLeft() { stepSelection(ComposedTextSelection.expandLeft) }

    func shrinkSelectionLeft() { stepSelection(ComposedTextSelection.shrinkLeft) }

    func shrinkSelectionRight() { stepSelection(ComposedTextSelection.shrinkRight) }

    func expandSelectionRight() { stepSelection(ComposedTextSelection.expandRight) }

    private func stepSelection(_ step: (NSRange, String) -> NSRange?) {
        let current = NSRange(location: selectedWordOffset, length: selectedWordLength)
        guard let next = step(current, originalSentence) else { return }
        selectedWordOffset = next.location
        selectedWordLength = next.length
        updateEditorFromSelection()
    }

    // MARK: - Đồng bộ editor theo vùng chọn

    func updateEditorFromSelection() {
        self.saveTarget = DefinitionSaveTarget(pinnedAsName: self.pinnedSaveAsNameType)
        self.saveToBookSpecific = self.pinnedSaveToBookSpecific
        let ns = originalSentence as NSString
        guard selectedWordOffset >= 0 && selectedWordOffset + selectedWordLength <= ns.length else { return }
        let word = ns.substring(with: NSRange(location: selectedWordOffset, length: selectedWordLength))
        // Bỏ khoảng trắng / ký tự ẩn ở hai đầu ngay lúc chọn: từ điển lưu khoá đã cắt, để nguyên thì chip không khớp và
        // `saveDefinition` tưởng đã đổi cụm nên không đóng panel. Vùng chọn giữ nguyên để nút ‹ › nhích qua được khoảng trắng.
        self.selectedTextForDefinition = word.trimmingCharacters(in: .whitespacesAndNewlines)
        self.junkPatternInput = word
        definitionSession.meaningRevision += 1
        loadDefinitionData()
    }

    // MARK: - Tra cứu

    /// `query` mặc định là `selectedTextForDefinition` — chuỗi đã map về **text gốc**, đúng cho các
    /// trang tra Hán-Việt/từ điển ở panel Dịch. Truyền `query` tường minh khi cần tra đúng **chữ người
    /// dùng đang thấy** (nút "Tìm").
    func performQuickLookup(using engine: SearchEngine, query: String? = nil) {
        let word = (query ?? selectedTextForDefinition).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return }

        let rawUrl = engine.urlTemplate.replacingOccurrences(of: "%s", with: word)
        guard let encoded = rawUrl.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: encoded),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else { return }

        // Present one immutable URL snapshot. A fresh identity also guarantees
        // the browser cannot reuse the previous lookup request.
        let route = ReaderLookupRoute(urlString: url.absoluteString)
        // Sheet Dịch đang mở thì `ReaderView` không trình bày thêm được cover: phải đi cover gắn
        // **trong** sheet đó (`ReaderView+SelectionSheets`). Nút "Tìm" (chưa có sheet) đi `lookupRoute`.
        if showingDefinitionSheet {
            self.definitionLookupRoute = route
        } else {
            self.lookupRoute = route
        }
    }

    /// Nút "Tìm" của menu bôi đen (1.3.334, thế chỗ nút Check rule cũ): tra cụm đang bôi đen bằng
    /// Google. Đi qua **đúng** `performQuickLookup` để chỉ có một chỗ mở URL và một chỗ chốt scheme
    /// http/https — không tự dựng đường mở Safari thứ hai.
    ///
    /// Tra **`selectedDisplayedText`**, tức đúng chữ đang bôi đen (bản dịch khi bật dịch), **không**
    /// phải `selectedTextForDefinition` (chuỗi gốc đã map ngược) — người dùng bôi tiếng Việt thì mong
    /// Google tìm tiếng Việt. Vẫn có đường lùi về chuỗi gốc nếu vì lý do nào đó chưa có chữ hiển thị.
    func searchSelectionOnGoogle() {
        let displayed = selectedDisplayedText.trimmingCharacters(in: .whitespacesAndNewlines)
        performQuickLookup(
            using: SearchEngine(
                name: "Google",
                urlTemplate: "https://www.google.com/search?q=%s"
            ),
            query: displayed.isEmpty ? nil : displayed
        )
    }

    /// Tra một từ qua **7** tầng theo đúng thứ tự ưu tiên của pipeline dịch, để màn Dịch nói rõ
    /// nghĩa đang đến từ đâu. Thứ tự này là hợp đồng với UI — đổi thứ tự là đổi nghĩa hiển thị.
    /// Nhãn nguồn cũng là hợp đồng: `ReaderView+Suggestions` chọn nguồn lên chip theo đúng nhãn (Names/VietPhrase
    /// Riêng/Chung, Pronoun, Phiên âm — xếp theo màn quản lý chứ không theo thứ tự này), suy màu chip từ tiền tố
    /// "Names" / nhãn Pronoun và badge R/C từ hậu tố "(Riêng)" / "(Chung)". Màn Quản lý nghĩa nhận nhóm Pronoun bằng
    /// cùng hằng `ManageDefinitionsDraft.pronounSource`.
    func getDictionaryMatches(for word: String) -> [DictionaryMatchInfo] {
        Self.dictionaryMatches(for: word, bookId: bookId)
    }

    /// `bookId == nil` (sheet Sửa từ của từ điển chung mở không kèm truyện) ⇒ bỏ hai nguồn "(Riêng)", không nạp từ
    /// điển của một truyện rỗng vào bộ nhớ đệm.
    nonisolated static func dictionaryMatches(for word: String, bookId: String?) -> [DictionaryMatchInfo] {
        var matches: [DictionaryMatchInfo] = []
        guard !word.isEmpty else { return matches }

        let manager = TranslationManager.shared
        let bookDicts: (vietPhrase: TrieDictionary?, names: TrieDictionary?)
        if let bookId {
            bookDicts = manager.getBookDictionaries(for: bookId)
        } else {
            bookDicts = (nil, nil)
        }

        // 1. Book Names
        if let bookNames = bookDicts.names,
           let match = bookNames.findLongestMatch(text: word, startIndex: 0),
           match.length == word.utf16.count {
            matches.append(DictionaryMatchInfo(source: "Names (Riêng)", translation: match.value))
        }

        // 2. Global Names
        var namesTranslation: String? = nil
        if let customNames = manager.customNamesDict,
           let match = customNames.findLongestMatch(text: word, startIndex: 0),
           match.length == word.utf16.count {
            namesTranslation = match.value
        } else if !manager.deletedNames.contains(word),
                  let names = manager.namesDict,
                  let match = names.findLongestMatch(text: word, startIndex: 0),
                  match.length == word.utf16.count {
            namesTranslation = match.value
        }
        if let trans = namesTranslation {
            matches.append(DictionaryMatchInfo(source: "Names (Chung)", translation: trans))
        }

        // 3. Pronouns
        if let pronouns = manager.pronounsDict,
           let match = pronouns.findLongestMatch(text: word, startIndex: 0),
           match.length == word.utf16.count {
            matches.append(DictionaryMatchInfo(source: ManageDefinitionsDraft.pronounSource, translation: match.value))
        }

        // 5. Book VietPhrase
        if let bookVP = bookDicts.vietPhrase,
           let match = bookVP.findLongestMatch(text: word, startIndex: 0),
           match.length == word.utf16.count {
            matches.append(DictionaryMatchInfo(source: "VietPhrase (Riêng)", translation: match.value))
        }

        // 6. Global VietPhrase
        var vpTranslation: String? = nil
        if let customVP = manager.customVietPhraseDict,
           let match = customVP.findLongestMatch(text: word, startIndex: 0),
           match.length == word.utf16.count {
            vpTranslation = match.value
        } else if !manager.deletedVietPhrase.contains(word),
                  let vp = manager.vietPhraseDict,
                  let match = vp.findLongestMatch(text: word, startIndex: 0),
                  match.length == word.utf16.count {
            vpTranslation = match.value
        }
        if let trans = vpTranslation {
            matches.append(DictionaryMatchInfo(source: "VietPhrase (Chung)", translation: trans))
        }

        // 7. PhienAm
        let phienAm = ReaderSelectionCoordinator.hanViet(for: word)
        if !phienAm.isEmpty {
            matches.append(DictionaryMatchInfo(source: ManageDefinitionsDraft.phienAmSource, translation: phienAm))
        }

        return matches
    }
}
