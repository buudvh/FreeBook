import Foundation
import os

/// **Bảng tra** của bộ lọc name dựng từ bộ chữ hiệu lực (`LocalNameFilterCharSetStore`, 1.3.1167) — thay cho các hằng số /
/// bảng `static let` cũ của `LocalNameFilterRules`. Bất biến; `current` giữ một bản cho cả tiến trình, dựng lại lười ở lần
/// đọc đầu sau khi store ghi (`invalidate`) hoặc khi khôi phục sao lưu đổi chuỗi lưu trữ (theo dõi
/// `UserDefaults.didChangeNotification`, so chuỗi thô). Đọc `current` = một lần khoá + giữ tham chiếu ⇒ vòng lặp dài nên
/// chụp một lần (`let tables = LocalNameFilterCharTables.current`).
///
/// Cách ghép giữ y bảng cũ (= Python): hư từ của bộ luật đánh dấu cả `function`, `placeBadStart`, `rightLight` (Python:
/// `PLACE_BAD_START = FUNCTION_CHARS + …`, `RIGHT_LIGHT = FUNCTION_CHARS + …`); đuôi yếu phía LAC = Đuôi yếu + bộ thêm;
/// lời sau tên người 1 chữ ⇒ `personAfterSingle`, 2 chữ ⇒ cặp `personAfterPairs`. Chữ ngoài BMP không vào bảng UTF-16
/// (bộ luật chỉ xét chữ BMP).
final class LocalNameFilterCharTables: Sendable {
    typealias ID = LocalNameFilterCharSetID
    typealias CharClass = LocalNameFilterRules.CharClass

    /// 65.536 ô theo đơn vị UTF-16 — `LocalNameFilterRules.has`.
    let classTable: [UInt16]
    private let scalarSets: [ID: Set<UInt32>]
    private let wordLists: [ID: [LocalNameFilterWord]]
    let personAfterPairs: Set<UInt32>
    let lacWeakSuffixScalars: Set<UInt32>
    let demoLeftUnits: Set<UInt16>
    /// Bộ đuôi **dò** (`LocalNameFilterSuffixStore.detectionSuffixes`): nghĩa / vị trí lấy theo dòng cùng chữ của file gốc
    /// (không có ⇒ nghĩa = chữ, đặt sau).
    let detectionSuffixes: [LocalNameFilter.Suffix]

    init(entries: [ID: [String]], baseLines: [LocalNameFilterSuffixListParser.Line]) {
        func list(_ id: ID) -> [String] { entries[id] ?? [] }

        var table = [UInt16](repeating: 0, count: 65_536)
        func mark(_ id: ID, _ cls: CharClass) {
            for entry in list(id) {
                let units = Array(entry.utf16)
                if units.count == 1 { table[Int(units[0])] |= cls.rawValue }
            }
        }
        mark(.functionChars, [.function, .placeBadStart, .rightLight])
        mark(.placeBadStartExtra, .placeBadStart)
        mark(.rightLightExtra, .rightLight)
        mark(.locativeBefore, .locative)
        mark(.weakSuffix, .weakSuffix)
        mark(.familySuffix, .family)
        mark(.kinshipTitle, .kinship)
        mark(.namePartTail, .namePartTail)
        mark(.givenBad, .givenBad)
        mark(.placeInnerBad, .placeInnerBad)
        mark(.numerals, .numeral)
        mark(.headLight, .headLight)
        mark(.lacFunctionChars, .lacFunction)
        mark(.trailLight, .trailLight)
        var pairs = Set<UInt32>()
        for word in list(.personAfter) {
            let units = Array(word.utf16)
            if units.count == 1 {
                table[Int(units[0])] |= CharClass.personAfterSingle.rawValue
            } else if units.count == 2 {
                pairs.insert(LocalNameFilterRules.pair(units[0], units[1]))
            }
        }
        classTable = table
        personAfterPairs = pairs

        var sets: [ID: Set<UInt32>] = [:]
        var words: [ID: [LocalNameFilterWord]] = [:]
        for id in ID.allCases {
            switch id.unit {
            case .character:
                sets[id] = Set(list(id).compactMap { $0.unicodeScalars.first?.value })
            case .word:
                words[id] = list(id).map { LocalNameFilterWord($0) }
            case .detectionSuffix:
                break
            }
        }
        scalarSets = sets
        wordLists = words
        lacWeakSuffixScalars = (sets[.weakSuffix] ?? []).union(sets[.lacWeakSuffixExtra] ?? [])
        demoLeftUnits = Set((sets[.demoLeft] ?? []).compactMap { $0 <= 0xFFFF ? UInt16($0) : nil })

        var baseByKey: [String: LocalNameFilterSuffixListParser.Line] = [:]
        for line in baseLines where baseByKey[line.key] == nil { baseByKey[line.key] = line }
        detectionSuffixes = list(.detectionSuffixes).compactMap { entry -> LocalNameFilter.Suffix? in
            guard let parsed = LocalNameFilterCharSetStore.parseDetectionEntry(entry) else { return nil }
            let base = baseByKey[parsed.key]
            return LocalNameFilter.Suffix(
                key: parsed.key,
                meaning: base?.value.meaning ?? parsed.key,
                kind: parsed.kind,
                position: base?.value.position ?? .after
            )
        }
    }

    /// Tập code point của bộ một-chữ.
    func scalars(_ id: ID) -> Set<UInt32> { scalarSets[id] ?? [] }

    /// Các cụm của bộ cụm chữ.
    func words(_ id: ID) -> [LocalNameFilterWord] { wordLists[id] ?? [] }

    @inline(__always)
    func has(_ unit: UInt16, _ cls: CharClass) -> Bool {
        classTable[Int(unit)] & cls.rawValue != 0
    }

    /// `has` theo code point (phía LAC): chữ ngoài BMP không thuộc tập nào.
    @inline(__always)
    func has(scalar: UInt32, _ cls: CharClass) -> Bool {
        scalar <= 0xFFFF && has(UInt16(scalar), cls)
    }

    // MARK: - Bản hiện hành

    private struct State {
        var tables: LocalNameFilterCharTables?
        /// Chuỗi lưu trữ lúc dựng `tables`.
        var raw: String?
        var isObserving = false
    }

    private static let state = OSAllocatedUnfairLock(initialState: State())

    /// Bảng của bộ chữ hiện hành (dựng nếu chưa có).
    static var current: LocalNameFilterCharTables {
        if let tables = state.withLock({ $0.tables }) { return tables }
        let raw = LocalNameFilterCharSetStore.rawValue()
        let built = LocalNameFilterCharTables(
            entries: LocalNameFilterCharSetStore.shared.allEntries(),
            baseLines: LocalNameFilterSuffixStore.shared.base.lines
        )
        let (tables, needsObserver) = state.withLock { locked -> (LocalNameFilterCharTables, Bool) in
            if let existing = locked.tables { return (existing, false) }
            locked.tables = built
            locked.raw = raw
            let needsObserver = !locked.isObserving
            locked.isObserving = true
            return (built, needsObserver)
        }
        if needsObserver { observeRestores() }
        return tables
    }

    /// Store vừa ghi ⇒ dựng lại ở lần đọc kế.
    static func invalidate() {
        state.withLock { $0.tables = nil }
    }

    /// Khôi phục sao lưu ghi thẳng `UserDefaults` (không qua store) ⇒ so chuỗi lưu trữ, khác thì dựng lại.
    private static func observeRestores() {
        _ = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: nil
        ) { _ in
            let raw = LocalNameFilterCharSetStore.rawValue()
            state.withLock { locked in
                if locked.tables != nil, locked.raw != raw { locked.tables = nil }
            }
        }
    }
}
