import Foundation

/// Luật **tách tên** của Lọc name local (2026-12-01, anh Bửu: "phần tên trung từ 3-4 chữ cũng thường là họ + tên, nên chú
/// ý trong truyện có dùng tên 1 mình không để lấy tên"; "name nhật 4 chữ hoặc 3 chữ thường là cả họ và tên… chú ý trong
/// đoạn văn có trường hợp gọi chỉ họ và tên không"; "chỉ quan tâm các tên 2 chữ thôi, nhớ chú ý trường hợp họ đơn và họ
/// kép khác nhau"). Chạy cuối `LocalNameFilterOutputBuilder.withLAC` (sau luật rác và học tên Nhật), trên mọi **tên người**
/// còn lại — cả name đã có:
///
/// - Tên 3–4 chữ, không danh xưng, không kính ngữ Nhật = họ + tên **đúng 2 chữ**. Họ theo Danh sách họ của bộ lọc
///   (`LocalNameFilterDictionaries.surnameLength` — họ kép xét trước họ đơn): 叶凡尘 = 叶 + 凡尘, 欧阳明月 = 欧阳 + 明月;
///   司马懿 = 司马 + 1 chữ ⇒ không tách (không cắt nhầm thành 司 + 马懿); 林天宇杰 (họ đơn + 3 chữ) ⇒ không tách.
/// - Bật "Ưu tiên tên Nhật" và nghĩa là romaji hai từ ⇒ hai nửa theo bảng tên Nhật (đúng chỗ tách của phép ghép ra nghĩa đó,
///   hoặc họ trong bảng có romaji trùng từ đầu) — lấy cả **họ** lẫn tên, nửa nào 2 chữ (山中莉野 ⇒ 山中 = Yamanaka, 莉野 =
///   Rino; 春野樱 ⇒ chỉ 春野).
/// - Nghĩa phải tách được theo chữ: Hán-Việt một âm một chữ (số từ = số chữ, mọi từ viết hoa) hoặc romaji hai từ ⇒ nghĩa
///   phần tách = **nửa tương ứng** của nghĩa tên đầy đủ ("Diệp Phàm Trần" ⇒ "Phàm Trần"); tên Latin (罗塞尔 = "Russel") không
///   tách. Cờ "đoán" theo nửa đó.
/// - Phần tách thành hàng tên người mới khi: chưa có trong danh sách; không phải name đã có (Name / nghĩa đầu VP viết hoa);
///   không trong "Không phải name"; phần tên không phải họ / hậu tố Nhân danh; không có hư từ phía LAC; LAC (nếu từng gắn
///   nhãn thực thể cho nó) gắn tên người nhiều nhất; là từ thường của VP (明月 = "minh nguyệt") thì LAC phải gắn nó là tên
///   người nhiều hơn nhãn thường; và đứng **ngoài** mọi name của danh sách chứa nó ≥ "Ít nhất N lần"
///   (`LocalNameFilterTextCounter.standaloneCount` — 凡尘 trong 叶凡尘 không tính). Số lần của hàng = số lần đứng riêng.
///
/// Chưa có bản tham chiếu Python (`Docs/Plans/local-name-filter-lac/` không có trên máy làm luật này) ⇒ **chưa đo trên 11
/// truyện**; đường lùi "chỉ bộ luật" không chạy luật này.
struct LocalNameFilterGivenNames {
    typealias Word = LocalNameFilterWord

    /// Một tên người còn lại sau mọi luật.
    struct Person {
        let word: Word
        let name: LocalNameFilter.Name
    }

    /// Một hàng tên người tách ra.
    struct Derived {
        let word: Word
        let name: LocalNameFilter.Name
    }

    /// Độ dài tên đầy đủ được tách.
    static let fullLengths = 3...4
    /// Độ dài phần tách được lấy.
    static let partLength = 2

    let setup: LocalNameFilterSetup
    let dictionaries: LocalNameFilterDictionaries
    let counts: LocalNameFilterLACCounts
    let counter: LocalNameFilterTextCounter
    /// Bảng tên Nhật khi bật "Ưu tiên tên Nhật" (`nil` = tắt).
    let japanese: LocalNameFilterJapaneseNames?
    /// Tên Nhật học được trong lượt (để chỗ tách khớp nghĩa đã ghép).
    let japaneseLearned: [Word: LocalNameFilterJapaneseNames.Learned]

    /// Một nửa của tên đầy đủ.
    private struct Half {
        let word: Word
        let meaning: String
        let isGuessed: Bool
        /// Nửa đầu theo bảng tên Nhật (họ) — không áp luật "phần tên không phải họ".
        let isJapaneseSurname: Bool
    }

    /// `persons`: tên người còn lại (số lần giảm dần thì nghĩa lấy theo tên đầy đủ hay gặp nhất); `present`: mọi name của
    /// danh sách (mọi loại) — phần tách trùng một name thì bỏ, name chứa phần tách là "cụm chứa" khi đếm đứng riêng.
    func derive(from persons: [Person], present: [Word]) -> [Derived] {
        let presentSet = Set(present)
        var halves: [Word: (half: Half, source: Person)] = [:]
        var order: [Word] = []
        // Thứ tự cố định (số lần giảm dần rồi chữ Hán): danh sách vào theo thứ tự từ điển Swift, đổi giữa hai lần chụp.
        let ordered = persons.sorted { lhs, rhs in
            lhs.name.count != rhs.name.count ? lhs.name.count > rhs.name.count : lhs.word < rhs.word
        }
        for person in ordered {
            for half in split(person) where half.word.count == Self.partLength && !presentSet.contains(half.word)
                && halves[half.word] == nil {
                halves[half.word] = (half, person)
                order.append(half.word)
            }
        }
        guard !order.isEmpty else { return [] }
        var containers: [Word: [[UInt16]]] = [:]
        let wanted = Set(order)
        for word in present where word.count > Self.partLength {
            guard let units = word.ruleHanUnits else { continue }
            for start in 0...(word.count - Self.partLength) {
                let piece = word.slice(start, start + Self.partLength)
                if wanted.contains(piece), containers[piece]?.last != units { containers[piece, default: []].append(units) }
            }
        }
        var derived: [Derived] = []
        for word in order {
            guard let entry = halves[word],
                  let count = standaloneCount(entry.half, containers: containers[word] ?? []) else { continue }
            // Số chương: chương LAC gắn thực thể cho phần tách; LAC chưa từng gắn ⇒ lấy của tên đầy đủ (chỉ để tham khảo —
            // `Name.chapterCount` không luật / màn nào dùng).
            derived.append(Derived(word: word, name: LocalNameFilter.Name(
                term: word.string,
                meaning: entry.half.meaning,
                kind: .person,
                count: count,
                chapterCount: counts.entities[word]?.chapters.count ?? entry.source.name.chapterCount,
                title: nil,
                isGuessedMeaning: entry.half.isGuessed
            )))
        }
        return derived
    }

    // MARK: - Tách

    private func split(_ person: Person) -> [Half] {
        let word = person.word
        guard person.name.title == nil, Self.fullLengths.contains(word.count), word.ruleHanUnits != nil else { return [] }
        if let japanese, japanese.honorific(of: word) != nil { return [] }
        let words = person.name.meaning.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        if let japanese, words.count == 2, words.allSatisfy(LocalNameFilterJapaneseNames.isRomajiWord) {
            return japaneseHalves(word, words: words, table: japanese, isGuessed: person.name.isGuessedMeaning)
        }
        guard words.count == word.count, words.allSatisfy({ $0.first?.isUppercase == true }),
              dictionaries.surnameLength(of: word) == word.count - Self.partLength else { return [] }
        return [Half(
            word: word.suffix(Self.partLength),
            meaning: words.suffix(Self.partLength).joined(separator: " "),
            isGuessed: person.name.isGuessedMeaning,
            isJapaneseSurname: false
        )]
    }

    /// Hai nửa của tên Nhật có nghĩa romaji "Họ Tên": chỗ tách của phép ghép khi nó ra đúng nghĩa này (cờ đoán theo từng
    /// nửa), không thì họ trong bảng có romaji trùng từ đầu (nghĩa từ điển — không đoán).
    private func japaneseHalves(
        _ word: Word,
        words: [String],
        table: LocalNameFilterJapaneseNames,
        isGuessed: Bool
    ) -> [Half] {
        if let composed = table.composeDetail(word, learned: japaneseLearned), let parts = composed.parts,
           parts.count == 2, composed.text == words.joined(separator: " ") {
            return [
                Half(word: parts[0].word, meaning: words[0], isGuessed: parts[0].isGuessed, isJapaneseSurname: true),
                Half(word: parts[1].word, meaning: words[1], isGuessed: parts[1].isGuessed, isJapaneseSurname: false),
            ]
        }
        let first = LocalNameFilterJapaneseNames.normalized(words[0])
        for split in 1..<word.count where split <= table.maxPartLength && word.count - split <= table.maxPartLength {
            guard let surname = table.surnames[word.slice(0, split)],
                  LocalNameFilterJapaneseNames.normalized(surname.romaji) == first else { continue }
            return [
                Half(word: word.slice(0, split), meaning: words[0], isGuessed: isGuessed, isJapaneseSurname: true),
                Half(word: word.slice(split, word.count), meaning: words[1], isGuessed: isGuessed, isJapaneseSurname: false),
            ]
        }
        return []
    }

    // MARK: - Lọc

    /// Số lần đứng riêng khi phần tách qua mọi điều kiện (xem doc của type); `nil` = bỏ.
    private func standaloneCount(_ half: Half, containers: [[UInt16]]) -> Int? {
        let word = half.word
        guard let units = word.ruleHanUnits, !setup.blockedWords.contains(word),
              !word.scalars.contains(where: { setup.charTables.has(scalar: $0, .lacFunction) }) else { return nil }
        if !half.isJapaneseSurname {
            if let key = word.termKey, dictionaries.surnames[key] != nil { return nil }
            if setup.isPersonSuffix(word) { return nil }
        }
        let status = dictionaries.status(word: word)
        if status == .known { return nil }
        let entity = counts.entities[word]?.tally
        if let entity, entity.total > 0, entity.dominant != .person { return nil }
        if status == .common, Int32(entity?.person ?? 0) <= (counts.others[word] ?? 0) { return nil }
        let count = counter.standaloneCount(units: units, outside: containers)
        return count >= setup.minCount ? count : nil
    }
}
