import Foundation

/// Từ có trong từ điển riêng của truyện mà lớp từ điển khác cho nghĩa khác — người dùng thường không hiểu vì sao bản
/// dịch không theo mục mình vừa thêm. Lớp trên cùng là lớp app đang dùng (thứ tự của `TranslateUtils.lookupRawTranslation`).
struct AIBookDictionaryOverlap: Sendable, Equatable {
    struct Layer: Sendable, Equatable {
        let title: String
        let meaning: String
    }

    let word: String
    let layers: [Layer]

    /// Chỉ xét các lớp **Name** và VietPhrase riêng: VietPhrase chung khác nghĩa với Name là chuyện thường, liệt kê ra chỉ
    /// làm rối.
    static func find(names: [String: String], vps: [String: String], global: TranslationDictionaryState.Global) -> [Self] {
        Set(names.keys).union(vps.keys).sorted().compactMap { word in
            var layers: [Layer] = []
            func add(_ title: String, _ value: String?) {
                guard let value else { return }
                let meaning = TranslateUtils.getFirstMeaning(of: value)
                guard !meaning.isEmpty,
                      !layers.contains(where: { $0.meaning.caseInsensitiveCompare(meaning) == .orderedSame }) else { return }
                layers.append(Layer(title: title, meaning: meaning))
            }
            add("Name truyện", names[word])
            if let custom = AIBookDataInspector.exactValue(global.customNames, word) {
                add("Name chung", custom)
            } else if !global.deletedNames.contains(word) {
                add("Name chung", AIBookDataInspector.exactValue(global.names, word))
            }
            add("VietPhrase truyện", vps[word])
            return layers.count > 1 ? Self(word: word, layers: layers) : nil
        }
    }
}
