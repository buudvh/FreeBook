import Foundation

/// Gợi ý cách viết **chữ Hán** cho truy vấn gõ bằng âm Hán Việt và / hoặc **nghĩa** ở màn Tìm: `đấu phá thương khung` ⇒
/// `斗破苍穹`, `鬥破蒼穹`…; `đấu phá trời xanh` ⇒ 斗破 (âm Hán Việt) + từ có nghĩa đầu "trời xanh". Người dùng tự chọn; bấm
/// Tìm vẫn tìm đúng chữ đã gõ.
///
/// 1. Tách 2–8 âm tiết; mỗi âm tiết ⇒ tập chữ có âm đó (`HanVietReverseIndex`). Xét từng âm tiết: âm mang dấu ⇒ khớp
///    đúng dấu; âm không dấu ⇒ khớp bỏ dấu (gõ dấu một phần vẫn ra). Âm tiết không ra chữ nào ⇒ tập rỗng (đoạn Hán Việt
///    không đi qua âm đó, đoạn nghĩa vẫn có thể phủ nó).
/// 2. Đoạn **Hán Việt** — mỗi vị trí bắt đầu: hỏi Name (tuỳ chỉnh, chung) và VietPhrase (tuỳ chỉnh, chung) các khoá **có
///    thật** dài tới 6 chữ mà chữ thứ k thuộc tập của âm tiết thứ k (`FrozenTrieDictionary.keys(matchingCharacterSets:limit:)`,
///    đi cây có cắt nhánh — không thử mọi tổ hợp, không duyệt cả từ điển). Khoá nằm trong danh sách đã xoá chỉ bị bỏ ở từ
///    điển **chung** (từ điển tuỳ chỉnh vốn đã loại), giống `VietPhraseTokenizer`.
/// 3. Đoạn **nghĩa** (1.3.1255, anh Bửu: "tôi cần đoán được qua vp nữa"): mỗi cụm 1–8 âm tiết liền nhau khớp đúng **nghĩa
///    đầu** của một từ Name / VietPhrase (chung + tuỳ chỉnh) ⇒ chữ Hán của từ đó (`VietPhraseMeaningIndex`; dấu như bước 1,
///    lùi bỏ dấu khi không ứng viên nào khớp dấu). Tối đa `meaningWordsPerSpan` từ mỗi cụm; trùng (cuối, chữ) với đoạn Hán
///    Việt thì bỏ.
/// 4. Quy hoạch động ghép cả câu, giữ `pathsPerPosition` đường tốt nhất mỗi vị trí. Xếp: ít đoạn ⇒ ít đoạn một âm tiết ⇒
///    ít đoạn nghĩa (thuần Hán Việt trước) ⇒ ít đoạn VietPhrase (Name trước) ⇒ ít đoạn phồn thể (giản thể trước) ⇒ thứ tự
///    mã. Bỏ: đường trộn giản + phồn, đường có quá nửa số âm tiết là đoạn một âm tiết (chỉ là đoán chữ đồng âm), đường
///    nhiều hơn đường tốt nhất quá một đoạn.
///
/// Không dùng từ điển riêng truyện (màn Tìm không gắn truyện). Đồng bộ, vài ms (lần đầu sau khi từ điển chung đổi thêm thời
/// gian dựng bảng âm đảo) — caller gọi **ngoài main**. Bảng nghĩa (duyệt cả VietPhrase, cỡ giây) **không** dựng ở đây: chưa
/// sẵn ⇒ `Result.meaningIndexReady == false`, kết quả chỉ có đoạn Hán Việt; nơi gọi `await prepareMeaningIndex()` rồi tra lại.
enum ChineseQuerySuggester {
    static let minSyllables = 2
    static let maxSyllables = 8
    static let maxWordLength = 6
    /// Khoá tối đa mỗi từ điển cho mỗi vị trí bắt đầu (khoá dài được giữ trước).
    private static let keysPerLookup = 400
    /// Đoạn một chữ tối đa mỗi vị trí — chữ đơn chỉ để lấp chỗ, càng nhiều đồng âm càng là đoán.
    private static let singleCharacterEdgesPerStart = 16
    /// Từ tối đa mỗi cụm âm tiết của đoạn nghĩa.
    private static let meaningWordsPerSpan = 16
    private static let pathsPerPosition = 16
    private static let traditionalToSimplified = StringTransform("Traditional-Simplified")
    /// Dấu ngăn âm tiết của truy vấn — `VietPhraseMeaningIndex` tách nghĩa bằng cùng bộ này.
    static let separators: Set<Character> = ["-", ",", ".", "_", "/", "·", ":", ";", "!", "?", "\"", "'"]

    private struct Edge {
        let end: Int
        let word: String
        let isName: Bool
        let isTraditional: Bool
        let isSimplified: Bool
        /// Đoạn ghép qua nghĩa đầu (bước 3), không qua âm Hán Việt.
        var isMeaning = false
    }

    /// Từ của đoạn nghĩa trước khi thành `Edge` (chưa xét giản / phồn).
    private struct MeaningWord {
        let end: Int
        let word: String
        let isName: Bool
    }

    private struct EdgeKey: Hashable {
        let end: Int
        let word: String
    }

    private struct Path {
        var text = ""
        var segments = 0
        var singleSegments = 0
        var meaningSegments = 0
        var vietPhraseSegments = 0
        var traditionalSegments = 0
        var simplifiedSegments = 0

        /// `length` = số âm tiết đoạn phủ (đoạn nghĩa một âm tiết cũng tính là đoạn đơn).
        func appending(_ edge: Edge, length: Int) -> Path {
            var next = self
            next.text += edge.word
            next.segments += 1
            if length == 1 { next.singleSegments += 1 }
            if edge.isMeaning { next.meaningSegments += 1 }
            if !edge.isName { next.vietPhraseSegments += 1 }
            if edge.isTraditional { next.traditionalSegments += 1 }
            if edge.isSimplified { next.simplifiedSegments += 1 }
            return next
        }

        static func ranks(_ lhs: Path, before rhs: Path) -> Bool {
            (lhs.segments, lhs.singleSegments, lhs.meaningSegments, lhs.vietPhraseSegments, lhs.traditionalSegments,
             lhs.text)
                < (rhs.segments, rhs.singleSegments, rhs.meaningSegments, rhs.vietPhraseSegments,
                   rhs.traditionalSegments, rhs.text)
        }
    }

    /// Các âm tiết của truy vấn khi nó **có thể** có gợi ý (2–8 âm tiết chữ Latin); `nil` khi chắc chắn không — đủ rẻ
    /// để View gọi trên main mà ẩn hàng chip ngay, không chờ debounce.
    static func syllables(of query: String) -> [HanVietReverseIndex.Syllable]? {
        let tokens = query.split { $0.isWhitespace || separators.contains($0) }
        guard (minSyllables...maxSyllables).contains(tokens.count) else { return nil }
        var result: [HanVietReverseIndex.Syllable] = []
        for token in tokens {
            guard let syllable = HanVietReverseIndex.Syllable(String(token)) else { return nil }
            result.append(syllable)
        }
        return result
    }

    /// `meaningIndexReady == false` ⇒ bảng nghĩa chưa dựng nên kết quả **chỉ** có đoạn Hán Việt (trả ngay, không chờ) —
    /// nơi gọi `await prepareMeaningIndex()` rồi gọi lại để có thêm đoạn nghĩa.
    struct Result: Sendable {
        let suggestions: [String]
        let meaningIndexReady: Bool
    }

    /// Dựng bảng nghĩa cho từ điển chung hiện tại (một lần mỗi lần từ điển chung đổi; `await`, không giữ luồng).
    nonisolated static func prepareMeaningIndex() async {
        let snapshot = TranslationManager.shared.dictionaryState.globalSnapshot()
        _ = await VietPhraseMeaningIndex.prepare(global: snapshot.global, revision: snapshot.revision)
    }

    nonisolated static func suggestions(for query: String, limit: Int = 6) -> Result {
        guard limit > 0, let querySyllables = Self.syllables(of: query) else {
            return Result(suggestions: [], meaningIndexReady: true)
        }
        let startedAt = CFAbsoluteTimeGetCurrent()
        // Chỉ từ điển chung + số đổi của riêng nó: sửa từ điển riêng truyện không làm dựng lại hai bảng đảo.
        let snapshot = TranslationManager.shared.dictionaryState.globalSnapshot()
        var characterSets = [Set<UInt16>](repeating: [], count: querySyllables.count)
        if !snapshot.global.phienAm.isEmpty {
            let reverseIndex = HanVietReverseIndex.index(phienAm: snapshot.global.phienAm, revision: snapshot.revision)
            for (offset, syllable) in querySyllables.enumerated() {
                // Xét **từng** âm tiết: gõ dấu một phần ("đấu pha thương khung") thì âm không dấu vẫn khớp bỏ dấu.
                characterSets[offset] = reverseIndex.characters(for: syllable, matchingDiacritics: syllable.hasDiacritics)
            }
        }
        let meaningIndex = VietPhraseMeaningIndex.readyIndex(revision: snapshot.revision)
        let meaningWords = Self.meaningWords(syllables: querySyllables, global: snapshot.global, index: meaningIndex)
        let edges = wordEdges(characterSets: characterSets, meaningWords: meaningWords, global: snapshot.global)
        let results = bestPaths(edges: edges, syllableCount: querySyllables.count, limit: limit)
        // Không log từ khoá, chỉ số âm tiết.
        let ms = Int((CFAbsoluteTimeGetCurrent() - startedAt) * 1000)
        let edgeCount = edges.reduce(0) { $0 + $1.count }
        let meaningCount = edges.reduce(0) { $0 + $1.filter(\.isMeaning).count }
        AppLogger.shared.log(
            "🔎 [HanSuggest] syllables=\(querySyllables.count) edges=\(edgeCount) meaning=\(meaningCount) "
                + "index=\(meaningIndex == nil ? "chưa" : "có") results=\(results.count) ms=\(ms)"
        )
        return Result(suggestions: results, meaningIndexReady: meaningIndex != nil)
    }

    // MARK: - Từ có nghĩa đầu khớp một cụm âm tiết

    /// Theo vị trí bắt đầu: mọi từ có nghĩa đầu đúng bằng cụm `start..<start+L` (L = 1–8, không vượt cuối câu). Bảng chưa
    /// sẵn ⇒ không có đoạn nghĩa nào.
    private static func meaningWords(
        syllables: [HanVietReverseIndex.Syllable],
        global: TranslationDictionaryState.Global,
        index: VietPhraseMeaningIndex?
    ) -> [[MeaningWord]] {
        guard let index else { return syllables.map { _ in [] } }
        return syllables.indices.map { start in
            let longest = min(VietPhraseMeaningIndex.maxSyllables, syllables.count - start)
            return (1...longest).flatMap { span in
                index.matches(for: syllables[start..<(start + span)], global: global, limit: meaningWordsPerSpan)
                    .map { MeaningWord(end: start + span, word: $0.key, isName: $0.isName) }
            }
        }
    }

    // MARK: - Từ có thật bắt đầu ở mỗi âm tiết

    /// Đoạn Hán Việt (bước 2, cắt bớt chữ đơn) rồi đoạn nghĩa (bước 3) của mỗi vị trí bắt đầu. Đoạn Hán Việt dài đúng số
    /// chữ (mỗi âm một chữ BMP); đoạn nghĩa dài theo số âm tiết của cụm, chữ Hán dài bao nhiêu cũng được.
    private static func wordEdges(
        characterSets: [Set<UInt16>], meaningWords: [[MeaningWord]], global: TranslationDictionaryState.Global
    ) -> [[Edge]] {
        let sources: [(dictionary: FrozenTrieDictionary?, isName: Bool, deleted: Set<String>)] = [
            (global.customNames, true, []),
            (global.names, true, global.deletedNames),
            (global.customVietPhrase, false, []),
            (global.vietPhrase, false, global.deletedVietPhrase)
        ]
        var isNameByStart: [[String: Bool]] = []
        for start in characterSets.indices {
            var isNameByWord: [String: Bool] = [:]
            // Âm đầu không ra chữ Hán nào ⇒ không đoạn Hán Việt nào bắt đầu ở đây.
            guard !characterSets[start].isEmpty else {
                isNameByStart.append(isNameByWord)
                continue
            }
            let window = Array(characterSets[start..<min(start + maxWordLength, characterSets.count)])
            for source in sources {
                guard let dictionary = source.dictionary else { continue }
                for word in dictionary.keys(matchingCharacterSets: window, limit: keysPerLookup)
                where !source.deleted.contains(word) {
                    isNameByWord[word] = (isNameByWord[word] ?? false) || source.isName
                }
            }
            isNameByStart.append(isNameByWord)
        }

        var usedUnits: Set<UInt16> = []
        for words in isNameByStart {
            for word in words.keys { usedUnits.formUnion(word.utf16) }
        }
        for words in meaningWords {
            for meaningWord in words { usedUnits.formUnion(meaningWord.word.utf16) }
        }
        let scripts = scriptClasses(of: usedUnits)

        var edgesByStart: [[Edge]] = []
        for (start, isNameByWord) in isNameByStart.enumerated() {
            var edges: [Edge] = isNameByWord.map { word, isName in
                Edge(
                    end: start + word.utf16.count,
                    word: word,
                    isName: isName,
                    isTraditional: word.utf16.contains { scripts.traditional.contains($0) },
                    isSimplified: word.utf16.contains { scripts.simplified.contains($0) }
                )
            }
            // Name trước, giản thể trước, rồi thứ tự mã — quyết định chữ đơn nào được giữ khi cắt bớt.
            edges.sort { lhs, rhs in
                (lhs.isName ? 0 : 1, lhs.isTraditional ? 1 : 0, lhs.word)
                    < (rhs.isName ? 0 : 1, rhs.isTraditional ? 1 : 0, rhs.word)
            }
            var singles = 0
            var kept = edges.filter { edge in
                guard edge.end == start + 1 else { return true }
                singles += 1
                return singles <= singleCharacterEdgesPerStart
            }
            // Đoạn nghĩa thêm sau bộ lọc chữ đơn (đã giới hạn mỗi cụm ở `meaningWords`); trùng đoạn Hán Việt thì bỏ.
            var seen = Set(kept.map { EdgeKey(end: $0.end, word: $0.word) })
            for meaningWord in meaningWords[start]
            where seen.insert(EdgeKey(end: meaningWord.end, word: meaningWord.word)).inserted {
                kept.append(Edge(
                    end: meaningWord.end,
                    word: meaningWord.word,
                    isName: meaningWord.isName,
                    isTraditional: meaningWord.word.utf16.contains { scripts.traditional.contains($0) },
                    isSimplified: meaningWord.word.utf16.contains { scripts.simplified.contains($0) },
                    isMeaning: true
                ))
            }
            edgesByStart.append(kept)
        }
        return edgesByStart
    }

    /// Chữ **riêng phồn thể** (đổi khi chuyển phồn → giản, giữ nguyên khi chuyển ngược) và chữ **riêng giản thể**
    /// (ngược lại). Chữ đổi cả hai chiều hoặc không đổi là trung tính. Chuyển cả lô trong một lần gọi, mỗi chữ một dòng
    /// để không ăn luật ghép cụm; số dòng lệch thì coi mọi chữ là trung tính (không bỏ nhầm đường nào).
    private static func scriptClasses(of units: Set<UInt16>) -> (traditional: Set<UInt16>, simplified: Set<UInt16>) {
        let ordered = units.sorted()
        let text = ordered.map { String(decoding: [$0], as: UTF16.self) }.joined(separator: "\n")
        guard !ordered.isEmpty,
              let toSimplified = text.applyingTransform(traditionalToSimplified, reverse: false)?
                .components(separatedBy: "\n"),
              let toTraditional = text.applyingTransform(traditionalToSimplified, reverse: true)?
                .components(separatedBy: "\n"),
              toSimplified.count == ordered.count, toTraditional.count == ordered.count
        else { return ([], []) }
        var traditional: Set<UInt16> = []
        var simplified: Set<UInt16> = []
        for (offset, unit) in ordered.enumerated() {
            let original = String(decoding: [unit], as: UTF16.self)
            let changesToSimplified = toSimplified[offset] != original
            let changesToTraditional = toTraditional[offset] != original
            if changesToSimplified && !changesToTraditional { traditional.insert(unit) }
            if changesToTraditional && !changesToSimplified { simplified.insert(unit) }
        }
        return (traditional, simplified)
    }

    // MARK: - Ghép cả câu

    private static func bestPaths(edges: [[Edge]], syllableCount: Int, limit: Int) -> [String] {
        var pending: [[Path]] = Array(repeating: [], count: syllableCount + 1)
        pending[0] = [Path()]
        for position in 0..<syllableCount {
            let current = pruned(pending[position])
            pending[position] = []
            guard !current.isEmpty else { continue }
            for edge in edges[position] {
                let length = edge.end - position
                for path in current {
                    let next = path.appending(edge, length: length)
                    // Tên truyện chỉ viết một kiểu chữ: trộn giản + phồn là ghép sai. Đoạn một chữ chỉ tăng dần nên
                    // vượt nửa số âm tiết ở đây là vượt ở cả câu ⇒ cắt sớm.
                    guard next.traditionalSegments == 0 || next.simplifiedSegments == 0,
                          next.singleSegments * 2 <= syllableCount else { continue }
                    pending[edge.end].append(next)
                }
            }
        }
        let complete = pruned(pending[syllableCount])
        guard let fewestSegments = complete.first?.segments else { return [] }
        return complete
            .filter { $0.segments <= fewestSegments + 1 }
            .prefix(limit)
            .map(\.text)
    }

    /// Sắp theo thứ hạng, bỏ chữ trùng (cùng chữ, cách tách khác), giữ `pathsPerPosition` đường.
    private static func pruned(_ paths: [Path]) -> [Path] {
        var seen: Set<String> = []
        var kept: [Path] = []
        for path in paths.sorted(by: Path.ranks) where seen.insert(path.text).inserted {
            kept.append(path)
            if kept.count == pathsPerPosition { break }
        }
        return kept
    }
}
