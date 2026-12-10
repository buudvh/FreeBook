import Foundation

/// Bảng tra ngược **nghĩa đầu** của Name / VietPhrase (chung + tuỳ chỉnh) ⇒ khoá chữ Hán, để màn Tìm đoán chữ Hán qua nghĩa
/// (`ChineseQuerySuggester`, 1.3.1255 — anh Bửu: "hiện tại chỉ đoán được qua hán việt, tôi cần đoán được qua vp nữa"; chọn:
/// chỉ nghĩa đầu, dấu như âm Hán Việt, dựng lần gõ đầu).
///
/// Gọn bộ nhớ (VietPhrase cỡ trăm nghìn – triệu mục): **không** giữ chuỗi nghĩa. Mỗi mục = băm FNV-1a 64 bit các âm tiết
/// **bỏ dấu** của nghĩa đầu + vị trí khoá chữ Hán trong một pool UTF-16 nối liền + từ điển nguồn (16 byte); sắp theo băm, tra
/// bằng tìm nhị phân. Lúc tra, mỗi ứng viên được kiểm lại bằng nghĩa đọc thẳng từ từ điển nguồn — loại băm trùng và xét dấu
/// (mỗi cụm chỉ vài ứng viên nên rẻ).
///
/// Nghĩa vào bảng: phần trước dấu ngăn đầu tiên `/` `¦` `|` (như `TranslateUtils.getFirstMeaning`), 1–8 âm tiết chữ Latin
/// tiếng Việt (`HanVietReverseIndex.Syllable`, tách như truy vấn — `ChineseQuerySuggester.separators`); khoá ≤ 16 đơn vị
/// UTF-16. Từ điển tuỳ chỉnh thắng từ điển chung cùng khoá; khoá đã xoá của từ điển chung bị bỏ (như `VietPhraseTokenizer`).
/// Không dùng từ điển riêng truyện.
///
/// Dựng lần đầu cần, **ngoài khoá** trên một task nền (gộp mọi người chờ cùng revision — `prepare`), nhớ theo
/// `TranslationDictionaryState.globalSnapshot().revision` (chỉ đổi khi từ điển chung đổi). Người tra đồng bộ chỉ lấy bản đã
/// sẵn (`readyIndex`), không bao giờ chờ dựng — review 1.3.1256: dựng trong `NSLock` trên task tách rời của mỗi lượt gõ
/// từng chặn nhiều luồng của pool concurrency vài giây. Log `🔎 [HanSuggest] Dựng bảng nghĩa …`.
struct VietPhraseMeaningIndex: Sendable {
    enum Source: UInt8, Sendable {
        case customNames, names, customVietPhrase, vietPhrase

        var isName: Bool { self == .customNames || self == .names }

        func dictionary(in global: TranslationDictionaryState.Global) -> FrozenTrieDictionary? {
            switch self {
            case .customNames: return global.customNames
            case .names: return global.names
            case .customVietPhrase: return global.customVietPhrase
            case .vietPhrase: return global.vietPhrase
            }
        }
    }

    struct Match: Sendable {
        let key: String
        let isName: Bool
    }

    private struct Record: Sendable {
        let hash: UInt64
        let keyOffset: UInt32
        let keyLength: UInt16
        let source: Source
    }

    static let maxSyllables = 8
    private static let maxKeyLength = 16

    private let records: [Record]
    private let pool: [UInt16]

    // MARK: - Tra

    /// Khoá có nghĩa đầu đúng bằng `syllables` (đủ số âm tiết, theo thứ tự). Âm có dấu khớp đúng dấu; không ứng viên nào qua
    /// thì lùi về khớp bỏ dấu cho cả cụm (gõ sai dấu vẫn ra — như `HanVietReverseIndex.characters` lùi cho từng âm).
    func matches(
        for syllables: ArraySlice<HanVietReverseIndex.Syllable>,
        global: TranslationDictionaryState.Global,
        limit: Int
    ) -> [Match] {
        guard !syllables.isEmpty, syllables.count <= Self.maxSyllables, limit > 0 else { return [] }
        let target = Self.hash(folded: syllables.map(\.folded))
        var strict = MatchList()
        var loose = MatchList()
        var position = lowerBound(of: target)
        while position < records.count, records[position].hash == target {
            let record = records[position]
            position += 1
            let start = Int(record.keyOffset)
            let key = String(decoding: pool[start..<(start + Int(record.keyLength))], as: UTF16.self)
            guard let dictionary = record.source.dictionary(in: global),
                  let hit = dictionary.findLongestMatch(text: key, startIndex: 0),
                  hit.length == key.utf16.count,
                  let entry = Self.syllables(ofFirstMeaning: hit.value),
                  entry.count == syllables.count else { continue }
            var foldedEqual = true
            var exactEqual = true
            for (query, candidate) in zip(syllables, entry) {
                guard query.folded == candidate.folded else { foldedEqual = false; break }
                if query.hasDiacritics, query.exact != candidate.exact { exactEqual = false }
            }
            guard foldedEqual else { continue }
            loose.add(key, isName: record.source.isName)
            if exactEqual { strict.add(key, isName: record.source.isName) }
        }
        let chosen = strict.isEmpty ? loose : strict
        return Array(chosen.matches.prefix(limit))
    }

    private func lowerBound(of hash: UInt64) -> Int {
        var low = 0
        var high = records.count
        while low < high {
            let middle = (low + high) / 2
            if records[middle].hash < hash { low = middle + 1 } else { high = middle }
        }
        return low
    }

    /// Khoá theo thứ tự gặp, bỏ trùng (cùng khoá ở Name và VietPhrase ⇒ một mục, tính là Name).
    private struct MatchList {
        private(set) var matches: [Match] = []
        private var indexByKey: [String: Int] = [:]

        var isEmpty: Bool { matches.isEmpty }

        mutating func add(_ key: String, isName: Bool) {
            if let index = indexByKey[key] {
                if isName { matches[index] = Match(key: key, isName: true) }
                return
            }
            indexByKey[key] = matches.count
            matches.append(Match(key: key, isName: isName))
        }
    }

    // MARK: - Nghĩa đầu ⇒ âm tiết

    static func isTokenSeparator(_ character: Character) -> Bool {
        character.isWhitespace || ChineseQuerySuggester.separators.contains(character)
    }

    /// Phần trước dấu ngăn nghĩa đầu tiên — cùng luật `TranslateUtils.getFirstMeaning` (nghĩa đầu rỗng ⇒ không có nghĩa).
    private static func firstMeaning(of value: String) -> Substring {
        value.prefix { $0 != "/" && $0 != "¦" && $0 != "|" }
    }

    /// Âm tiết của nghĩa đầu; `nil` khi có chữ không phải âm tiết, rỗng hoặc quá `maxSyllables`.
    private static func syllables(ofFirstMeaning value: String) -> [HanVietReverseIndex.Syllable]? {
        var result: [HanVietReverseIndex.Syllable] = []
        for token in firstMeaning(of: value).split(whereSeparator: isTokenSeparator) {
            guard result.count < maxSyllables, let syllable = HanVietReverseIndex.Syllable(String(token)) else { return nil }
            result.append(syllable)
        }
        return result.isEmpty ? nil : result
    }

    // MARK: - Băm (FNV-1a 64 bit; âm tiết ngăn nhau bằng một byte 0x20)

    private static let fnvOffset: UInt64 = 0xcbf2_9ce4_8422_2325
    private static let fnvPrime: UInt64 = 0x0000_0100_0000_01b3

    private static func mix(_ hash: UInt64, _ byte: UInt8) -> UInt64 {
        (hash ^ UInt64(byte)) &* fnvPrime
    }

    private static func hash(folded: [String]) -> UInt64 {
        var hash = fnvOffset
        for (offset, syllable) in folded.enumerated() {
            if offset > 0 { hash = mix(hash, 0x20) }
            for byte in syllable.utf8 { hash = mix(hash, byte) }
        }
        return hash
    }

    // MARK: - Bản nhớ theo revision

    private static let cacheLock = NSLock()
    private static var cached: (revision: UInt64, index: VietPhraseMeaningIndex)?
    private static var building: (revision: UInt64, task: Task<VietPhraseMeaningIndex, Never>)?

    /// Bản đã dựng cho đúng `revision`; chưa có ⇒ `nil` (không dựng, không chờ).
    static func readyIndex(revision: UInt64) -> VietPhraseMeaningIndex? {
        cacheLock.withLock {
            guard let cached, cached.revision == revision else { return nil }
            return cached.index
        }
    }

    /// Bản cho đúng `revision`: có sẵn ⇒ trả ngay; chưa có ⇒ dựng một lần trên task nền (mọi lượt gọi cùng revision chờ
    /// chung task đó — `await`, không giữ luồng). Bản cũ bỏ **trước** khi dựng để không giữ hai bảng cùng lúc.
    static func prepare(global: TranslationDictionaryState.Global, revision: UInt64) async -> VietPhraseMeaningIndex {
        let task: Task<VietPhraseMeaningIndex, Never> = cacheLock.withLock {
            if let cached, cached.revision == revision {
                let ready = cached.index
                return Task { ready }
            }
            if let building, building.revision == revision { return building.task }
            cached = nil
            let task = Task.detached(priority: .utility) { () -> VietPhraseMeaningIndex in
                let startedAt = CFAbsoluteTimeGetCurrent()
                let built = Self.build(from: global)
                Self.cacheLock.withLock {
                    // Từ điển đã đổi tiếp trong lúc dựng ⇒ lượt mới hơn đang dựng, không ghi đè.
                    if Self.building?.revision == revision { Self.building = nil }
                    if (Self.cached?.revision ?? 0) < revision || Self.cached == nil { Self.cached = (revision, built) }
                }
                let ms = Int((CFAbsoluteTimeGetCurrent() - startedAt) * 1000)
                let kilobytes = (built.records.count * MemoryLayout<Record>.stride + built.pool.count * 2) / 1024
                AppLogger.shared.log("🔎 [HanSuggest] Dựng bảng nghĩa: \(built.records.count) mục, ~\(kilobytes) KB, \(ms) ms")
                return built
            }
            building = (revision, task)
            return task
        }
        return await task.value
    }

    private static func build(from global: TranslationDictionaryState.Global) -> VietPhraseMeaningIndex {
        var builder = Builder()
        let customNameKeys = keys(of: global.customNames)
        let customVietPhraseKeys = keys(of: global.customVietPhrase)
        builder.add(global.customNames, source: .customNames) { _ in false }
        builder.add(global.names, source: .names) {
            customNameKeys.contains($0) || global.deletedNames.contains($0)
        }
        builder.add(global.customVietPhrase, source: .customVietPhrase) { _ in false }
        builder.add(global.vietPhrase, source: .vietPhrase) {
            customVietPhraseKeys.contains($0) || global.deletedVietPhrase.contains($0)
        }
        let records = builder.records.sorted {
            ($0.hash, $0.source.rawValue, $0.keyOffset) < ($1.hash, $1.source.rawValue, $1.keyOffset)
        }
        return VietPhraseMeaningIndex(records: records, pool: builder.pool)
    }

    /// Khoá của từ điển tuỳ chỉnh (nhỏ) — để từ điển chung cùng khoá nhường.
    private static func keys(of dictionary: FrozenTrieDictionary?) -> Set<String> {
        guard let dictionary else { return [] }
        var keys: Set<String> = []
        dictionary.walkEntries(decodeValues: false) { key, _ in
            keys.insert(key)
            return true
        }
        return keys
    }

    private struct Builder {
        var records: [Record] = []
        var pool: [UInt16] = []
        /// Âm bỏ dấu của từng chữ đã gặp (`nil` = không phải âm tiết): vài chục nghìn chữ khác nhau cho hàng triệu nghĩa ⇒
        /// chuẩn hoá mỗi chữ một lần.
        private var foldedByToken: [String: String?] = [:]

        mutating func add(_ dictionary: FrozenTrieDictionary?, source: Source, skip: (String) -> Bool) {
            guard let dictionary else { return }
            records.reserveCapacity(records.count + dictionary.wordCount)
            dictionary.walkEntries(decodeValues: true) { key, value in
                let length = key.utf16.count
                guard let value, length > 0, length <= VietPhraseMeaningIndex.maxKeyLength,
                      let hash = foldedHash(ofFirstMeaning: value), !skip(key) else { return true }
                records.append(Record(
                    hash: hash, keyOffset: UInt32(pool.count), keyLength: UInt16(length), source: source
                ))
                pool.append(contentsOf: key.utf16)
                return true
            }
        }

        /// Băm của các âm bỏ dấu của nghĩa đầu — cùng phép băm với `VietPhraseMeaningIndex.hash(folded:)`.
        private mutating func foldedHash(ofFirstMeaning value: String) -> UInt64? {
            var hash = VietPhraseMeaningIndex.fnvOffset
            var count = 0
            let meaning = VietPhraseMeaningIndex.firstMeaning(of: value)
            for token in meaning.split(whereSeparator: VietPhraseMeaningIndex.isTokenSeparator) {
                count += 1
                guard count <= VietPhraseMeaningIndex.maxSyllables, let folded = folded(String(token)) else { return nil }
                if count > 1 { hash = VietPhraseMeaningIndex.mix(hash, 0x20) }
                for byte in folded.utf8 { hash = VietPhraseMeaningIndex.mix(hash, byte) }
            }
            return count > 0 ? hash : nil
        }

        private mutating func folded(_ token: String) -> String? {
            if let known = foldedByToken[token] { return known }
            let parsed = HanVietReverseIndex.Syllable(token)?.folded
            foldedByToken.updateValue(parsed, forKey: token)
            return parsed
        }
    }
}
