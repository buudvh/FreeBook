import Foundation

/// Ghép nghĩa cho **một name lẻ** ngoài lượt lọc — đúng `LocalNameFilterMeaningBuilder` của bộ lọc (đường hàng phía LAC:
/// cả từ trong từ điển ⇒ phủ trọn cả từ ⇒ phần riêng + nghĩa đuôi dài nhất của danh sách người dùng ⇒ phần tên riêng; tên
/// người ⇒ phần tên + danh xưng = hậu tố Nhân danh dài nhất; tiền tố của tên Latin). Dùng cho gói tạm tự cập nhật theo danh
/// sách hậu tố / tiền tố (`LocalNameFilterDraftRefresher`, plan 2026-11-27-nghia-ten-tay-huyen mục 6) và màn duyệt ghép lại
/// sau khi thêm hậu tố.
///
/// Ghép lại được (`canRecompose`): địa danh, tổ chức (không phải họ tộc), thuật ngữ và — từ plan 2026-11-27-phan-loai-name
/// L11 — **tên người** (sửa hậu tố Nhân danh / tiền tố ⇒ ghép lại). Họ tộc có cách ghép riêng — giữ nghĩa lúc lọc. Hàng bộ
/// luật địa danh / tổ chức lúc lọc cũng lấy hậu tố dài nhất của danh sách (2026-11-28); ghép lại ở đây chỉ khác khi danh
/// sách không còn đuôi đã dò (lúc lọc ⇒ âm Hán-Việt viết thường đặt sau, ở đây ⇒ phần tên riêng như name không đuôi).
///
/// Danh xưng 1 chữ (哥 兄…) lúc lọc cần bằng chứng của cả lượt (≥ 3 tên khác nhau đứng trước) mà ở đây không có ⇒ chỉ giữ
/// khi nghĩa máy ghép trước đó đã dùng nó (`previousMeaning` kết thúc bằng nghĩa của danh xưng): "Lâm ca" không thành
/// "Lâm Ca" chỉ vì người dùng sửa một hậu tố khác.
///
/// Chụp từ điển của truyện một lần lúc tạo (`LocalNameFilterDictionaries.capture`), nhớ kết quả như bộ lọc. **Không khoá**:
/// dùng trên một task.
final class LocalNameFilterMeaningComposer {
    private let setup: LocalNameFilterSetup
    private let dictionaries: LocalNameFilterDictionaries
    private let latinModel: LocalNameFilterLatinModel?
    private let suffixes: [LocalNameFilter.Suffix]
    private let prefixes: [LocalNameFilter.Suffix]
    /// "Nới đoán tên Latin" hiệu lực của truyện — mặc định cho mọi name không có ghi đè riêng.
    private let loosensLatin: Bool
    /// Bảng tên Nhật khi truyện bật "Ưu tiên tên Nhật" (`nil` = tắt hoặc thiếu bảng).
    private let japaneseNames: LocalNameFilterJapaneseNames?
    /// Bộ ghép theo từng bộ công tắc (dựng khi cần): "Nới đoán tên Latin" — name ghi đè công tắc ở màn Sửa từ (2026-11-28,
    /// mockup N6) dùng bộ còn lại, các bộ chung bản chụp từ điển, chỉ khác `LocalNameFilterProperNames.loosensLatinCore` —
    /// và hai công tắc "Tiền tố" / "Hậu tố" của name (1.3.1187; trước là một công tắc chung 1.3.1182) — tắt ⇒ bộ dựng với
    /// danh sách đó rỗng (`affixSetup`).
    private var builders: [BuilderKey: LocalNameFilterMeaningBuilder] = [:]
    /// Bộ luật với danh sách tiền tố và / hoặc hậu tố rỗng — cho name tắt một / hai công tắc; khoá = `BuilderKey.affixMask`.
    private var partialSetups: [Int: LocalNameFilterSetup] = [:]
    private let configuration: LocalNameFilter.Configuration

    private struct BuilderKey: Hashable {
        let loosensLatin: Bool
        let usesPrefixes: Bool
        let usesSuffixes: Bool

        /// 1 = tiền tố bật, 2 = hậu tố bật.
        var affixMask: Int { (usesPrefixes ? 1 : 0) | (usesSuffixes ? 2 : 0) }
    }
    /// Tên Nhật học được từ các tên của gói đang ghép lại (`primeJapanese`).
    private var japaneseLearned: [LocalNameFilterWord: LocalNameFilterJapaneseNames.Learned] = [:]

    /// `nil` ⇒ VietPhrase chưa nạp (không ghép được). `latinModel` khác `nil` ⇒ như bật "Ưu tiên tên Latin" có mô hình.
    /// `suffixes` / `prefixes` = danh sách hiệu lực **của truyện** (`LocalNameFilterSuffixStore.allSuffixes(bookId:)` /
    /// `LocalNameFilterPrefixStore.allPrefixes(bookId:)` — Chung + Riêng truyện); `loosensLatin` = công tắc "Nới đoán tên
    /// Latin" hiệu lực của truyện (`LocalNameFilterLatinPreferenceStore.loosensLatin(bookId:)`); `japaneseNames` khác `nil`
    /// ⇒ như bật "Ưu tiên tên Nhật" có bảng (chỗ gọi nạp qua `LocalNameFilterJapaneseNamesGate` khi truyện bật
    /// `LocalNameFilterLatinPreferenceStore.japanese`). Không có mặc định để chỗ gọi nào cũng phải truyền đúng bản của truyện.
    /// Gọi ngoài main.
    init?(
        bookId: String,
        suffixes: [LocalNameFilter.Suffix],
        latinModel: LocalNameFilterLatinModel?,
        prefixes: [LocalNameFilter.Suffix],
        loosensLatin: Bool,
        japaneseNames: LocalNameFilterJapaneseNames?
    ) {
        guard let dictionaries = LocalNameFilterDictionaries.capture(bookId: bookId) else { return nil }
        let configuration = LocalNameFilter.Configuration(
            minCount: 1,
            suffixes: suffixes,
            blockedTerms: [],
            prefersLatinNames: latinModel != nil,
            prefixes: prefixes,
            loosensLatinGuess: loosensLatin,
            prefersJapaneseNames: japaneseNames != nil
        )
        setup = LocalNameFilterSetup(configuration: configuration, dictionaries: dictionaries, rulesV3: true)
        self.configuration = configuration
        self.dictionaries = dictionaries
        self.latinModel = latinModel
        self.suffixes = suffixes
        self.prefixes = prefixes
        self.loosensLatin = loosensLatin
        self.japaneseNames = japaneseNames
    }

    /// Bộ ghép cho một bộ công tắc nới / tiền tố / hậu tố (nhớ lại để dùng cho các name sau).
    private func builder(
        loosensLatin loose: Bool,
        usesPrefixes: Bool = true,
        usesSuffixes: Bool = true
    ) -> LocalNameFilterMeaningBuilder {
        let key = BuilderKey(loosensLatin: loose, usesPrefixes: usesPrefixes, usesSuffixes: usesSuffixes)
        if let cached = builders[key] { return cached }
        let built = LocalNameFilterMeaningBuilder(
            setup: affixSetup(key),
            dictionaries: dictionaries,
            properNames: LocalNameFilterProperNames(
                dictionaries: dictionaries, latinModel: latinModel,
                prefixes: usesPrefixes ? prefixes : [], affixes: usesSuffixes ? suffixes : [],
                loosensLatinCore: loose,
                japaneseNames: japaneseNames
            )
        )
        built.properNames.japaneseLearned = japaneseLearned
        builders[key] = built
        return built
    }

    /// Bộ luật như `setup` nhưng danh sách tiền tố và / hoặc hậu tố đang tắt thì rỗng (hậu tố tắt ⇒ không danh xưng, không
    /// nghĩa đuôi theo danh sách). Cả hai bật ⇒ chính `setup`.
    private func affixSetup(_ key: BuilderKey) -> LocalNameFilterSetup {
        guard !(key.usesPrefixes && key.usesSuffixes) else { return setup }
        if let cached = partialSetups[key.affixMask] { return cached }
        var partial = configuration
        if !key.usesSuffixes { partial.suffixes = [] }
        if !key.usesPrefixes { partial.prefixes = [] }
        let built = LocalNameFilterSetup(configuration: partial, dictionaries: dictionaries, rulesV3: true)
        partialSetups[key.affixMask] = built
        return built
    }

    /// Đợt 12 của tên Nhật: học tên rời từ các tên người của gói (`LocalNameFilterJapaneseNames.learn`, như lượt lọc) trước
    /// khi ghép lại — gói có 夏目津一 thì 津一 vẫn ra Tsuichi. Danh xưng bóc theo hậu tố Nhân danh (danh xưng 1 chữ cần bằng
    /// chứng của cả lượt nên không bóc). Tắt "Ưu tiên tên Nhật" ⇒ không làm gì.
    func primeJapanese(personTerms: [String]) {
        guard let japanese = japaneseNames else { return }
        let properNames = builder(loosensLatin: loosensLatin).properNames
        let cores = personTerms.map { term -> (core: LocalNameFilterWord, dictionaryMeaning: String?) in
            let word = LocalNameFilterWord(term.trimmingCharacters(in: .whitespacesAndNewlines))
            var core = word
            if let title = setup.personTitle(of: word, surnameLength: dictionaries.surnameLength(of: word), titles: []) {
                core = word.dropLast(title.key.count)
            }
            if let honorific = japanese.honorific(of: core) { core = honorific.core }
            return (core, properNames.nameLike(core))
        }
        japaneseLearned = japanese.learn(cores)
        for built in builders.values { built.properNames.japaneseLearned = japaneseLearned }
    }

    /// **Dấu** của những gì quyết định nghĩa máy ghép ngoài từ điển: danh sách hậu tố + danh sách tiền tố (chữ, nghĩa, loại,
    /// vị trí) + công tắc "Ưu tiên tên Latin" + công tắc "Nới đoán tên Latin" + công tắc "Ưu tiên tên Nhật" (dòng `jp=1`
    /// chỉ có khi bật ⇒ gói tạm cũ / truyện không bật giữ nguyên dấu, không ghép lại) **của truyện** (giá trị hiệu lực; ghi
    /// đè theo name ở màn Sửa từ không vào dấu — nó đi theo từng name trong `autoMeanings` và được áp lúc ghép lại). Gói tạm nhớ
    /// dấu lần ghép gần nhất (`LocalNameFilterDraft.meaningSignature`); trùng dấu hiện tại ⇒ không ghép lại — nếu không, mỗi lần trang đầu hiện ra hàng bộ luật địa danh / tổ chức mà danh
    /// sách đã xoá đuôi đã dò có thể đổi nghĩa theo đường ghép ở đây dù người dùng không đổi gì. Hai danh sách là bản hiệu
    /// lực **của truyện** (Chung + Riêng, `allSuffixes(bookId:)` / `allPrefixes(bookId:)`) ⇒ sửa danh sách Riêng cũng đổi
    /// dấu; không có mặc định — mọi chỗ tính dấu phải cùng một cách, lệch một chỗ là gói tạm ghép lại mỗi lần hoặc không
    /// bao giờ. Có thêm số phiên bản luật ghép (`rulesVersion`): đổi luật ghép ⇒ tăng số ⇒ mọi gói tạm ghép lại một lần
    /// (nghĩa người dùng đã sửa vẫn giữ).
    static func signature(
        suffixes: [LocalNameFilter.Suffix],
        prefersLatinNames: Bool,
        prefixes: [LocalNameFilter.Suffix],
        loosensLatin: Bool,
        prefersJapaneseNames: Bool
    ) -> String {
        func line(_ item: LocalNameFilter.Suffix) -> String {
            "\(item.key)=\(item.meaning)|\(item.kind.rawValue)|\(item.position.rawValue)"
        }
        let suffixLines = suffixes.map(line).sorted()
        let prefixLines = prefixes.map { "prefix:" + line($0) }.sorted()
        var tail = ["latin=\(prefersLatinNames ? 1 : 0)", "loose=\(loosensLatin ? 1 : 0)", "rules=\(rulesVersion)"]
        if prefersJapaneseNames { tail.append("jp=1") }
        return (suffixLines + prefixLines + tail).joined(separator: "\n").sha256()
    }

    /// Phiên bản luật ghép nghĩa trong dấu gói tạm. 2 = 2026-11-28: hậu tố dài nhất cho cả hàng bộ luật, phủ trọn chỉ cho
    /// tên Latin. 3 = 2026-11-28: tên kiểu Latin bỏ tiền tố / hậu tố rồi xét phần lõi (`latinAffixed`: 古赫密斯语 ⇒ "cổ
    /// Hermes ngữ"). 4 = 2026-11-28: lõi tên kiểu Latin tin Name / VP riêng (图铎家族 ⇒ "Tudor gia tộc") + công tắc "Nới
    /// đoán tên Latin". 5 = 2026-12-01 (1.3.1181): tiền tố Nhân danh ghép cả tên người kiểu Hán (老张 ⇒ "lão Trương"). 6 =
    /// 2026-12-07: mỗi Phân loại một danh sách tiền tố / hậu tố, name chỉ ghép với danh sách đúng loại của nó (青云宗 xếp
    /// Địa danh không lấy 宗 = tông của danh sách Tổ chức). 7 = 2026-12-10 (1.3.1266): danh xưng của tên người theo "Nghĩa
    /// đứng" của hậu tố Nhân danh ("Trước tên" ⇒ "trưởng lão Ban Sâm"; trước đó luôn đặt sau). 8 = 2026-12-15: tên kiểu
    /// Latin chỉ bỏ tiền tố / hậu tố **dài nhất** khớp, không lùi về mục ngắn nằm trong nó (梅婶婶 từng ra "Mem thẩm" —
    /// cắt đôi 婶婶; nay "Mai thẩm thẩm"). 9 = 2026-12-16: dấu ngăn tên thêm `・` `‧` `-` `－` `—` `．`… (约翰－史密斯 ⇒
    /// "John Smith"; trước đó cả cụm vào mô hình, gặp dấu lạ là không đoán).
    static let rulesVersion = 9

    /// Loại ghép lại được: tên người, địa danh, tổ chức (không phải họ tộc), thuật ngữ.
    static func canRecompose(_ kind: LocalNameFilter.Kind) -> Bool {
        switch kind {
        case .person, .place, .sect, .term: return true
        case .family: return false
        }
    }

    /// Nghĩa máy ghép của `term` (chữ Hán) loại `kind`; loại không ghép lại được hoặc chữ rỗng ⇒ `nil`. `previousMeaning` =
    /// nghĩa máy ghép lần trước (chỉ dùng cho danh xưng 1 chữ của tên người — xem doc của type). `loosensLatin` = ghi đè
    /// công tắc "Nới đoán tên Latin" của riêng name này (`LocalNameFilterDraft.AutoMeaning.loosensLatin`); `nil` = theo
    /// truyện.
    /// `usesPrefixes` / `usesSuffixes` = hai công tắc "Tiền tố" / "Hậu tố" của riêng name này (`AutoMeaning.appliesPrefixes`
    /// / `appliesSuffixes`, 1.3.1187): `false` ⇒ ghép như danh sách đó rỗng; hậu tố tắt thì không danh xưng (cả danh xưng 1
    /// chữ / lấy từ từ điển).
    func meaning(
        term: String,
        kind: LocalNameFilter.Kind,
        previousMeaning: String? = nil,
        loosensLatin override: Bool? = nil,
        usesPrefixes: Bool = true,
        usesSuffixes: Bool = true
    ) -> (meaning: String, isGuessed: Bool)? {
        let word = LocalNameFilterWord(term.trimmingCharacters(in: .whitespacesAndNewlines))
        guard Self.canRecompose(kind), !word.isEmpty else { return nil }
        let withTitles = kind == .person && usesSuffixes
        let titles = withTitles ? singleCharacterTitle(of: word, previousMeaning: previousMeaning) : []
        let dictionaryTitle = withTitles ? dictionaryTitle(of: word, previousMeaning: previousMeaning) : nil
        let built = builder(loosensLatin: override ?? loosensLatin, usesPrefixes: usesPrefixes, usesSuffixes: usesSuffixes)
            .meaning(word: word, kind: kind, titles: titles, dictionaryTitle: dictionaryTitle)
        return (built.meaning, built.isGuessed)
    }

    /// Danh xưng lấy từ từ điển ở nghĩa trước (đợt 4, 2026-11-28 — cụm LAC cắt cụt được nối một chữ: 寒尸冥将 ⇒ "Hàn Thi Minh
    /// Tướng"): hai chữ cuối có trong từ điển và nghĩa trước kết thúc bằng " " + nghĩa đầu của nó. Bộ dựng nghĩa chỉ dùng
    /// khi danh sách hậu tố không có danh xưng nào khớp.
    private func dictionaryTitle(of word: LocalNameFilterWord, previousMeaning: String?) -> LocalNameFilterWord? {
        guard let previousMeaning, word.count >= 4 else { return nil }
        let pair = word.suffix(2)
        guard let raw = dictionaries.dictionaryValue(pair.string),
              let meaning = LocalNameFilterRules.firstReading(raw),
              previousMeaning.hasSuffix(" " + meaning) else { return nil }
        return pair
    }

    /// Danh xưng 1 chữ đã dùng ở nghĩa trước: chữ cuối là chữ thân tộc, là hậu tố Nhân danh của danh sách, và nghĩa trước
    /// kết thúc bằng " " + nghĩa của nó — hoặc **mở đầu** bằng nghĩa của nó + " " (danh xưng "Trước tên", 1.3.1266; nhận cả
    /// hai chiều để đổi "Nghĩa đứng" qua lại không làm mất danh xưng).
    private func singleCharacterTitle(of word: LocalNameFilterWord, previousMeaning: String?) -> Set<LocalNameFilterTermKey> {
        guard let previousMeaning, word.count >= 2, let key = word.suffix(1).termKey,
              LocalNameFilterRules.has(key[0], .kinship),
              let suffix = suffixes.first(where: { $0.kind == .person && $0.key == key.string }) else { return [] }
        let meaning = LocalNameFilterRules.firstReading(suffix.meaning) ?? suffix.key
        return previousMeaning.hasSuffix(" " + meaning) || previousMeaning.hasPrefix(meaning + " ") ? [key] : []
    }
}
