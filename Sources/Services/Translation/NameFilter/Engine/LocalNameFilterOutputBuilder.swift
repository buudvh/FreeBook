import Foundation

/// Bước cuối của một lần chụp ⇒ `LocalNameFilter.Snapshot`.
///
/// - Có model LAC (`withLAC`): hàng phía LAC + **bước hợp** của `lacpipe.py` — thêm hàng bộ luật (v3) chưa có, không phải
///   mảnh, không phải name đã có: địa danh / tổ chức / họ tộc (LAC hay sót 极星岛, 海神家族); tên người chỉ khi LAC từng gắn
///   PER cho đúng cụm đó (đếm thô, trước khi gộp). Hàng bộ luật cũng chịu L5 (`rank_prefix`). Sau khi hợp: L9 — name chưa
///   có ghép đúng hai hàng **Nhân danh** của danh sách, mỗi phần ≥ 2 chữ (姬晴|苟义) ⇒ bỏ (`glued_names`). Plan
///   2026-11-27-phan-loai-name. Rồi luật rác L17–L22 (`junk_reason`, 2026-11-28 — `LocalNameFilterJunkRules`): name chưa có
///   ghép từ hai name (`glued_entities`), giới từ + hậu tố (`prep_head`), chữ lặp / chữ số (`repeat_or_digit`), tên người
///   toàn từ thường (`common_phrase`), động từ + đuôi ở hàng bộ luật (`verb_head`), tên người + 1 chữ hiếm (`name_fragment`);
///   đợt 3 thêm lượng từ số đông đứng đầu (`quantity_head`, L25) và tên bị cắt giữa danh xưng (`title_fragment`, L24).
///   Cuối cùng (2026-12-01): học tên Nhật rồi **tách tên** — phần tên 2 chữ của tên người 3–4 chữ (và họ 2 chữ của tên
///   Nhật) đứng riêng đủ số lần ⇒ thêm hàng tên người (`LocalNameFilterGivenNames`).
/// - Đường lùi "chỉ bộ luật" (`rulesOnly`): hàng bộ luật (v2), kể cả name đã có — không có L5 / L9 / L17–L25 (như
///   `fallback_rules.py`).
///
/// Rồi lọc "Không phải name" (`user_blocked`), "Loại cần tìm" (`category_off`) và "Độ dài name" (`length_off`, L15 — đếm
/// code point, không tính `·`) — cả danh sách hiện dần, cả hai đường — và sắp theo số lần giảm dần, rồi chữ Hán theo code
/// point (`(−count, term)` của bản Python).
struct LocalNameFilterOutputBuilder {
    private typealias Reason = LocalNameFilterRules.Reason

    /// Một hàng bộ luật đã qua luật (hoặc là name đã có) — `LocalNameFilterEngine.decide` trả.
    struct RuleRow {
        let term: LocalNameFilterTermKey
        let name: LocalNameFilter.Name
        let isKnown: Bool
        /// Số chữ của đuôi đã dò khi hàng là địa danh / tổ chức (`rule["suffix"]` của Python), `nil` với tên người / họ tộc —
        /// luật rác L18 / L22.
        var suffixLength: Int? = nil
    }

    struct Result {
        let snapshot: LocalNameFilter.Snapshot
        /// Số hàng bộ luật thêm ở bước hợp (0 ở đường lùi).
        let unionAdded: Int
        /// Số hàng luật tách tên thêm (`LocalNameFilterGivenNames`, 0 ở đường lùi) — trước khi lọc "Không phải name" /
        /// "Loại cần tìm" / "Độ dài name".
        var givenAdded = 0
    }

    private struct Item {
        let word: LocalNameFilterWord
        let name: LocalNameFilter.Name
        let isKnown: Bool
        /// Hàng bộ luật thêm ở bước hợp (`"rule" in r`).
        var isRuleRow = false
        /// Hàng bộ luật: `RuleRow.suffixLength`.
        var ruleSuffixLength: Int?

        var junkRow: LocalNameFilterJunkRules.Row {
            LocalNameFilterJunkRules.Row(word: word, category: name.category, count: name.count, isRuleRow: isRuleRow,
                                         ruleSuffixLength: ruleSuffixLength)
        }
    }

    let setup: LocalNameFilterSetup
    let meanings: LocalNameFilterMeaningBuilder

    func rulesOnly(_ rows: [RuleRow], reasons: [String: Int], chaptersRead: Int) -> Result {
        let items = rows.map { Item(word: LocalNameFilterWord($0.term), name: $0.name, isKnown: $0.isKnown) }
        return Result(snapshot: finish(items, reasons: reasons, chaptersRead: chaptersRead), unionAdded: 0)
    }

    func withLAC(
        _ lac: LocalNameFilterLACPipeline.Output,
        ruleRows: [RuleRow],
        counts: LocalNameFilterLACCounts,
        counter: LocalNameFilterTextCounter,
        titles: Set<LocalNameFilterTermKey>,
        chaptersRead: Int
    ) -> Result {
        var items: [Item] = []
        items.reserveCapacity(lac.rows.count + ruleRows.count / 4)
        for row in lac.rows {
            let built = meanings.meaning(word: row.word, kind: row.kind, titles: titles,
                                         dictionaryTitle: row.dictionaryTitle)
            items.append(Item(word: row.word, name: LocalNameFilter.Name(
                term: row.word.string,
                meaning: built.meaning,
                kind: row.kind,
                count: row.count,
                chapterCount: row.chapterCount,
                title: built.title?.string,
                isGuessedMeaning: built.isGuessed
            ), isKnown: row.isKnown))
        }
        let have = Set(lac.rows.map(\.word))
        var reasons = lac.reasons
        var added = 0
        for row in ruleRows where !row.isKnown {
            let word = LocalNameFilterWord(row.term)
            guard !have.contains(word), !lac.fragments.contains(word) else { continue }
            switch row.name.kind {
            case .place, .sect, .family:
                break
            case .person:
                guard (counts.entities[word]?.tally.person ?? 0) >= 1 else { continue }
            case .term:
                continue
            }
            if LocalNameFilterRules.isRankPrefix(word) {
                reasons[Reason.rankPrefix, default: 0] += 1
                continue
            }
            items.append(Item(word: word, name: row.name, isKnown: false, isRuleRow: true,
                              ruleSuffixLength: row.suffixLength))
            added += 1
        }
        items = droppingGluedNames(items, reasons: &reasons)
        items = droppingJunk(items, counts: counts, counter: counter, reasons: &reasons)
        items = applyingJapaneseLearning(items, titles: titles)
        let given = givenNameItems(items, counts: counts, counter: counter)
        items += given
        return Result(snapshot: finish(items, reasons: reasons, chaptersRead: chaptersRead), unionAdded: added,
                      givenAdded: given.count)
    }

    /// Luật tách tên (2026-12-01, `LocalNameFilterGivenNames`): phần tên (và họ Nhật) 2 chữ của tên người 3–4 chữ đứng riêng
    /// đủ "Ít nhất N lần" ⇒ hàng tên người mới. Tên người nằm trong "Không phải name" không làm nguồn.
    private func givenNameItems(
        _ items: [Item],
        counts: LocalNameFilterLACCounts,
        counter: LocalNameFilterTextCounter
    ) -> [Item] {
        let properNames = meanings.properNames
        let splitter = LocalNameFilterGivenNames(
            setup: setup, dictionaries: meanings.dictionaries, counts: counts, counter: counter,
            japanese: properNames.japaneseNames, japaneseLearned: properNames.japaneseLearned
        )
        let persons = items
            .filter { $0.name.kind == .person && !setup.blockedWords.contains($0.word) }
            .map { LocalNameFilterGivenNames.Person(word: $0.word, name: $0.name) }
        return splitter.derive(from: persons, present: items.map(\.word)).map {
            Item(word: $0.word, name: $0.name, isKnown: false)
        }
    }

    /// Đợt 12 của tên Nhật (`jp_learn` ở mục 6 của `lacpipe.py`, chạy khi đã có đủ tên của lượt): học tên rời từ mọi tên
    /// người (cả name đã có) ⇒ dựng lại nghĩa tên người **chưa có** mà bảng học được làm khác đi (津一 ⇒ Tsuichi khi có
    /// 夏目津一). Lượt đầu dựng nghĩa không có bảng học (`LocalNameFilterEngine.snapshot` xoá trước mỗi lần chụp) ⇒ kết quả
    /// trùng Python (Python học trước rồi mới dựng nghĩa).
    private func applyingJapaneseLearning(_ items: [Item], titles: Set<LocalNameFilterTermKey>) -> [Item] {
        let properNames = meanings.properNames
        guard let japanese = properNames.japaneseNames else { return items }
        let cores = items.filter { $0.name.kind == .person }.map { item -> (core: LocalNameFilterWord, dictionaryMeaning: String?) in
            var core = item.word
            if let title = item.name.title { core = core.dropLast(LocalNameFilterWord(title).count) }
            if let honorific = japanese.honorific(of: core) { core = honorific.core }
            return (core, properNames.nameLike(core))
        }
        let learned = japanese.learn(cores)
        properNames.japaneseLearned = learned
        guard !learned.isEmpty else { return items }
        return items.map { item in
            guard item.name.kind == .person, !item.isKnown, properNames.nameLike(item.word) == nil,
                  properNames.latinAffixed(item.word, kind: .person) == nil else { return item }
            let title = meanings.personTitle(
                of: item.word, surnameLength: meanings.dictionaries.surnameLength(of: item.word), titles: titles,
                dictionaryTitle: nil
            )
            guard let built = meanings.japanesePerson(item.word, title: title, learned: learned),
                  built.meaning != meanings.japanesePerson(item.word, title: title, learned: [:])?.meaning else {
                return item
            }
            let name = LocalNameFilter.Name(
                term: item.name.term, meaning: built.meaning, kind: item.name.kind, count: item.name.count,
                chapterCount: item.name.chapterCount, title: built.title?.string, isGuessedMeaning: built.isGuessed
            )
            return Item(word: item.word, name: name, isKnown: item.isKnown, isRuleRow: item.isRuleRow,
                        ruleSuffixLength: item.ruleSuffixLength)
        }
    }

    /// L9 (`glued_names`): name chưa có = đúng hai hàng Nhân danh khác của danh sách (cả hàng đã có), mỗi phần ≥ 2 chữ.
    private func droppingGluedNames(_ items: [Item], reasons: inout [String: Int]) -> [Item] {
        let persons = Set(items.lazy.filter { $0.name.kind == .person }.map(\.word))
        guard persons.count >= 2 else { return items }
        return items.filter { item in
            guard !item.isKnown, item.word.count >= 4 else { return true }
            let word = item.word
            let glued = (2...(word.count - 2)).contains { split in
                persons.contains(word.slice(0, split)) && persons.contains(word.slice(split, word.count))
            }
            if glued { reasons[Reason.gluedNames, default: 0] += 1 }
            return !glued
        }
    }

    /// Luật rác L17–L25 + đợt 4 (`junk_reason` + `title_fragment` + `context_junk`): bảng tra dựng từ mọi hàng sau L9 (kể cả name đã có), chỉ xét name chưa có.
    private func droppingJunk(
        _ items: [Item],
        counts: LocalNameFilterLACCounts,
        counter: LocalNameFilterTextCounter,
        reasons: inout [String: Int]
    ) -> [Item] {
        let rows = items.map(\.junkRow)
        let rules = LocalNameFilterJunkRules(rows: rows, setup: setup, dictionaries: meanings.dictionaries, counts: counts,
                                            counter: counter)
        var kept: [Item] = []
        kept.reserveCapacity(items.count)
        for (item, row) in zip(items, rows) {
            if !item.isKnown, let reason = rules.reason(for: row) {
                reasons[reason, default: 0] += 1
            } else {
                kept.append(item)
            }
        }
        return kept
    }

    private func finish(_ items: [Item], reasons: [String: Int], chaptersRead: Int) -> LocalNameFilter.Snapshot {
        var reasons = reasons
        var kept: [Item] = []
        kept.reserveCapacity(items.count)
        for item in items {
            if setup.blockedWords.contains(item.word) {
                reasons[Reason.userBlocked, default: 0] += 1
            } else if !setup.categories.contains(item.name.category) {
                reasons[Reason.categoryOff, default: 0] += 1
            } else if !fitsLength(item.word) {
                reasons[Reason.lengthOff, default: 0] += 1
            } else {
                kept.append(item)
            }
        }
        kept.sort { lhs, rhs in
            lhs.name.count != rhs.name.count ? lhs.name.count > rhs.name.count : lhs.word < rhs.word
        }
        return LocalNameFilter.Snapshot(
            names: kept.map(\.name),
            knownCount: kept.reduce(0) { $0 + ($1.isKnown ? 1 : 0) },
            droppedByReason: reasons,
            chaptersRead: chaptersRead
        )
    }

    /// "Độ dài name" (L15).
    private func fitsLength(_ word: LocalNameFilterWord) -> Bool {
        let length = LocalNameFilterRules.nameLength(word)
        if length < setup.minLength { return false }
        if let maxLength = setup.maxLength, length > maxLength { return false }
        return true
    }
}
