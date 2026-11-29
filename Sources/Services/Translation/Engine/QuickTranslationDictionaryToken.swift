import Foundation

/// Ràng buộc từ điển cho `<ne>` / `<pn>` / `<vp>` / `<w>` / `<hv>` / `<ho>` / `<@tên>`.
///
/// Đây là điểm khác cốt lõi so với reference: reference biên dịch token từ điển thành
/// `([\p{Script=Han}A-Za-z0-9]{min,max})` rồi trả **nguyên văn** capture, nên `<pn>一人` khớp
/// "众人皆知他一人" và nuốt luôn "众人皆知他". Range chỉ giới hạn *độ dài*, không nói *cái gì* được
/// nuốt — nên điều kiện thật phải là "chuỗi tại vị trí capture là một entry của từ điển tương ứng",
/// và range chỉ còn vai trò cắt bớt ứng viên trie.
///
/// `{i}` chèn **nghĩa Việt** lấy từ trie, không giữ chữ Hán: rule quy định thứ tự từ trong câu Việt,
/// để chữ Hán lại cho tokenizer dịch sau sẽ ra thứ tự sai.
public struct QuickTranslationDictionaryToken {
    private let names: TrieDictionary?
    private let customNames: TrieDictionary?
    private let bookNames: TrieDictionary?
    private let pronouns: TrieDictionary?
    private let vietPhrase: TrieDictionary?
    private let customVietPhrase: TrieDictionary?
    private let bookVietPhrase: TrieDictionary?
    private let phienAm: [String: String]
    /// `<ho>` (1.3.1062): họ đang bật của danh sách họ, khoá 1–2 đơn vị UTF-16 → âm viết hoa sẵn.
    private let surnames: [String: String]
    /// `<@tên>` (1.3.1063): bảng tra của các token tùy chọn **đang bật** và có từ, theo tên.
    private let customTokens: [String: QuickTranslationCustomTokenStore.Table]

    /// Phân giải một lần cho mỗi lượt rewrite.
    ///
    /// `pronouns` luôn dùng khi đã nạp: `<pn>` là **ràng buộc của một rule người dùng chủ động viết**. Từ 1.3.1016 đây
    /// là **đường duy nhất** dịch bằng từ điển đại từ — công tắc `isTranslationPronounsEnabled` (từng cho tokenizer tra
    /// Pronouns cho mọi token) đã bỏ, tách từ ngoài rule không tra Pronouns nữa.
    /// Từ điển `Pronouns` vẫn là optional nên `pronounsDict == nil` vẫn cho `DICT_TOKEN_WITHOUT_DICTIONARY`.
    public static func resolve(bookId: String?) -> QuickTranslationDictionaryToken {
        let manager = TranslationManager.shared

        var bookVP: TrieDictionary? = nil
        var bookNames: TrieDictionary? = nil
        if let bookId = bookId {
            let dictionaries = manager.getBookDictionaries(for: bookId)
            bookVP = dictionaries.vietPhrase
            bookNames = dictionaries.names
        }

        return QuickTranslationDictionaryToken(
            names: manager.namesDict,
            customNames: manager.customNamesDict,
            bookNames: bookNames,
            pronouns: manager.pronounsDict,
            vietPhrase: manager.vietPhraseDict,
            customVietPhrase: manager.customVietPhraseDict,
            bookVietPhrase: bookVP,
            phienAm: manager.phienAmMap,
            surnames: QuickTranslationSurnameStore.shared.lookupTable(),
            customTokens: QuickTranslationCustomTokenStore.shared.lookupTables()
        )
    }

    /// Trạng thái nạp của một nhóm từ điển — nguồn của `DICT_TOKEN_WITHOUT_DICTIONARY`.
    public static func isAvailable(_ kind: QuickTranslationRuleElement.DictionaryKind) -> Bool {
        let manager = TranslationManager.shared
        switch kind {
        case .name:
            return manager.namesDict != nil || manager.customNamesDict != nil
        case .pronoun:
            return manager.pronounsDict != nil
        case .vietPhrase:
            return manager.vietPhraseDict != nil || manager.customVietPhraseDict != nil
        case .hanViet:
            return !manager.phienAmMap.isEmpty
        case .surname:
            return !QuickTranslationSurnameStore.shared.lookupTable().isEmpty
        case .custom:
            // Theo **từng tên** token, không theo nhóm: `QuickTranslationRuleStore+CustomTokenIssues` báo riêng.
            return true
        }
    }

    public func isUsable(_ kind: QuickTranslationRuleElement.DictionaryKind) -> Bool {
        switch kind {
        case .name: return names != nil || customNames != nil || bookNames != nil
        case .pronoun: return pronouns != nil
        case .vietPhrase: return vietPhrase != nil || customVietPhrase != nil || bookVietPhrase != nil
        case .hanViet: return !phienAm.isEmpty
        case .surname: return !surnames.isEmpty
        case .custom: return !customTokens.isEmpty
        }
    }

    /// `<hn>`: chuỗi số Hán → phiên âm Hán-Việt, **mỗi ký tự một âm**, ghép bằng dấu cách.
    ///
    /// Token `<hn>` là token **lớp ký tự** (đi qua `walkNumeral` như `<n>`), không phải token từ điển,
    /// nhưng nó cần bảng phiên âm — và đây là chỗ duy nhất trong engine giữ `phienAm`, nên phép render
    /// nằm ở đây thay vì ở `QuickTranslationNumberFormatter` (nơi mọi hàm render khác đều thuần, không
    /// chạm từ điển).
    ///
    /// Ghép bằng **dấu cách** chứ không dính liền: đó là cách `TranslateUtils.resolveTokenMeaning`
    /// (`TranslateUtils.swift:470`) đọc một token nhiều chữ Hán, và âm Hán-Việt vốn đọc rời từng tiếng —
    /// `三十` → `tam thập`, không phải `tamthập`.
    ///
    /// Ký tự không có trong bảng giữ **nguyên ký tự gốc**, đúng chính sách của `<hv>`: bảng thiếu một
    /// biến thể (`两`/`兩`) thì thà hiện chữ Hán còn hơn hiện chuỗi rỗng.
    public func hanVietReading(for value: String) -> String {
        var readings: [String] = []
        readings.reserveCapacity(value.count)
        for char in value {
            let key = String(char)
            readings.append(PhienAmReading.reading(of: key, in: phienAm))
        }
        return readings.joined(separator: " ")
    }

    /// Ứng viên tại một vị trí, **dài → ngắn**. Không dùng `findLongestMatch` một mình: nếu entry dài
    /// nhất làm phần literal phía sau không khớp thì matcher vẫn phải thử entry ngắn hơn.
    ///
    /// - Parameter window: chuỗi bắt đầu **đúng tại** vị trí capture, đã cắt tối đa `maxLength` đơn vị
    ///   UTF-16 để mỗi lời gọi trie không phải quét cả dòng.
    /// - Parameter customTokenName: tên token của `<@tên>` (`QuickTranslationRuleElement.customTokenName`); chỉ dùng khi
    ///   `kinds` có `.custom`.
    public func candidates(
        kinds: [QuickTranslationRuleElement.DictionaryKind],
        in window: String,
        minLength: Int,
        maxLength: Int,
        customTokenName: String? = nil
    ) -> [(length: Int, meaning: String)] {
        guard !window.isEmpty else { return [] }
        var byLength: [Int: String] = [:]

        for kind in kinds {
            if kind == .hanViet {
                // Độ dài ứng viên là đơn vị UTF-16 ⇒ chỉ nhận chữ dài đúng 1 đơn vị: chữ ngoài BMP (2 đơn vị) mà ghi
                // độ dài 1 là capture cắt đôi cặp surrogate (1.3.1080).
                if minLength <= 1, maxLength >= 1, byLength[1] == nil,
                   let first = window.first, first.utf16.count == 1, VietPhraseTokenizer.isChineseCharacter(first) {
                    let key = String(first)
                    byLength[1] = PhienAmReading.reading(of: key, in: phienAm)
                }
                continue
            }

            if kind == .surname {
                // Họ kép (2) trước họ đơn (1); matcher thử dài → ngắn và lùi nếu phần sau của mẫu không khớp.
                let longest = min(maxLength, window.utf16.count, QuickTranslationSurnameListParser.maxKeyUTF16Length)
                for length in stride(from: longest, through: max(minLength, 1), by: -1) where byLength[length] == nil {
                    guard let key = String(window.utf16.prefix(length)), let reading = surnames[key] else { continue }
                    byLength[length] = reading
                }
                continue
            }

            if kind == .custom {
                // Token tắt / đã xoá / trống ⇒ không có bảng ⇒ không ứng viên ⇒ rule không khớp (dòng rule vẫn giữ).
                guard let customTokenName, let table = customTokens[customTokenName] else { continue }
                let longest = min(maxLength, window.utf16.count, table.maxKeyLength)
                for length in stride(from: longest, through: max(minLength, 1), by: -1) where byLength[length] == nil {
                    guard let key = String(window.utf16.prefix(length)), let meaning = table.meanings[key] else { continue }
                    byLength[length] = meaning
                }
                continue
            }

            for dictionary in dictionaries(for: kind) {
                for match in dictionary.findAllPrefixMatches(text: window, startIndex: 0) {
                    guard match.length >= minLength, match.length <= maxLength else { continue }
                    guard byLength[match.length] == nil else { continue }
                    let meaning = TranslateUtils.getFirstMeaning(of: match.value)
                    guard !meaning.isEmpty else { continue }
                    byLength[match.length] = meaning
                }
            }
        }

        return byLength
            .sorted { $0.key > $1.key }
            .map { (length: $0.key, meaning: $0.value) }
    }

    /// Thứ tự tầng giữ đúng theo `TranslateUtils.lookupRawTranslation`: riêng truyện thắng dùng chung.
    private func dictionaries(for kind: QuickTranslationRuleElement.DictionaryKind) -> [TrieDictionary] {
        switch kind {
        case .name:
            return [bookNames, customNames, names].compactMap { $0 }
        case .pronoun:
            return [pronouns].compactMap { $0 }
        case .vietPhrase:
            return [bookVietPhrase, customVietPhrase, vietPhrase].compactMap { $0 }
        case .hanViet, .surname, .custom:
            return []
        }
    }
}
