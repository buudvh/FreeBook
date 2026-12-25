import Foundation

/// Đổi tên tiếng Việt người dùng (hoặc AI) đưa ra sang chữ Hán có trong truyện, để tìm trong nội dung gốc.
enum AIBookTermResolver {
    /// Các cách viết chữ Hán của `term`, chắc chắn nhất trước. `term` đã là chữ Hán ⇒ chính nó. Rỗng = không tra được.
    ///
    /// Thứ tự: từ điển riêng của truyện → Name / VietPhrase chung tự thêm → đoán theo âm Hán Việt và nghĩa
    /// (`ChineseQuerySuggester`, có thể ra nhiều cách viết, nơi gọi giữ những cách thật sự có trong truyện).
    static func chineseForms(of term: String, bookId: String) async -> [String] {
        guard !TranslateUtils.containsChinese(term) else { return [term] }
        let book = AIBookDataInspector.shared.fetchBookDictionaryValues(bookId: bookId)
        let ownKeys = keys(meaning: term, in: book.names) + keys(meaning: term, in: book.vps)
        if !ownKeys.isEmpty { return unique(ownKeys) }

        let global = TranslationManager.shared.dictionaryState.read()
        let customKeys = (global.customNameRecords + global.customVPRecords)
            .filter { hasMeaning(term, in: $0.value) }
            .map(\.key)
        if !customKeys.isEmpty { return unique(customKeys) }

        await ChineseQuerySuggester.prepareMeaningIndex()
        return ChineseQuerySuggester.suggestions(for: term, limit: 12).suggestions
    }

    private static func keys(meaning term: String, in dictionary: [String: String]) -> [String] {
        dictionary.filter { hasMeaning(term, in: $0.value) }.map(\.key).sorted { $0.count > $1.count }
    }

    private static func hasMeaning(_ term: String, in value: String) -> Bool {
        value.components(separatedBy: CharacterSet(charactersIn: "/¦|")).contains {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(term) == .orderedSame
        }
    }

    private static func unique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.filter { seen.insert($0).inserted }
    }
}
