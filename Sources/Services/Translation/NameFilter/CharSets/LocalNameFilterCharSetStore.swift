import Foundation

/// Chủ dữ liệu **bộ chữ của luật lọc** (`LocalNameFilterCharSetID`, 1.3.1167): bản gốc ở code (`builtInEntries`; đuôi dò từ
/// file gốc `NameFilterSuffixes.txt`), phần người dùng sửa ở `UserDefaults` khoá `localNameFilterCharSetOverrides` = JSON
/// `{"format":1,"sets":{"<id>":[mục…]}}` — mỗi bộ đã sửa lưu **trọn** danh sách hiệu lực; bộ trùng bản gốc thì không lưu
/// (khôi phục mặc định = xoá mục của bộ). Chỉ có bản Chung (mọi truyện). Khoá chữ thường không dấu chấm ⇒
/// `BackupSettingsArchiver` tự gói.
///
/// Mỗi lần ghi ⇒ `LocalNameFilterCharTables.invalidate()` (bộ lọc dựng lại bảng tra ở lần đọc kế — có hiệu lực từ lần lọc
/// sau). Không phát thay đổi cho View: màn đọc lại sau mỗi lần ghi / `onAppear`. Ghi tuần tự bằng khoá (đổi nguồn, ghép lại
/// nghĩa chạy ngoài main có thể đọc cùng lúc).
///
/// Mục của bộ đuôi dò là chuỗi `chữ|loại` (`detectionEntry`); bộ khác là chữ / cụm chữ Hán.
final class LocalNameFilterCharSetStore: @unchecked Sendable {
    typealias ID = LocalNameFilterCharSetID

    static let shared = LocalNameFilterCharSetStore()

    static let userDefaultsKey = "localNameFilterCharSetOverrides"
    static let format = 1
    /// Trần số mục một bộ (bộ lớn nhất — đuôi dò — khoảng 1.300).
    static let maxCount = 5_000
    /// Khoá đuôi dò dài tối đa (bằng khoá danh sách Hậu tố).
    static let detectionKeyMaxLength = LocalNameFilterSuffixListParser.maxKeyLength

    private struct Payload: Codable {
        var format: Int
        var sets: [String: [String]]
    }

    private let lock = NSLock()

    private init() {}

    // MARK: - Đọc

    /// Danh sách hiệu lực của bộ (bản sửa nếu có, không thì bản gốc).
    func entries(_ id: ID) -> [String] {
        loadOverrides()[id.rawValue] ?? defaultEntries(id)
    }

    /// Bản gốc của bộ.
    func defaultEntries(_ id: ID) -> [String] {
        guard id.unit == .detectionSuffix else { return id.builtInEntries }
        return LocalNameFilterSuffixStore.shared.base.lines.filter(\.isDetectable).map {
            Self.detectionEntry(key: $0.key, kind: $0.value.kind)
        }
    }

    func isModified(_ id: ID) -> Bool {
        loadOverrides()[id.rawValue] != nil
    }

    /// Mọi bộ hiệu lực một lần (dựng bảng tra).
    func allEntries() -> [ID: [String]] {
        let overrides = loadOverrides()
        var result: [ID: [String]] = [:]
        for id in ID.allCases { result[id] = overrides[id.rawValue] ?? defaultEntries(id) }
        return result
    }

    /// Số bộ đang khác bản gốc.
    func modifiedCount() -> Int {
        let overrides = loadOverrides()
        return ID.allCases.filter { overrides[$0.rawValue] != nil }.count
    }

    // MARK: - Mục đuôi dò

    static func detectionEntry(key: String, kind: LocalNameFilter.SuffixKind) -> String {
        "\(key)|\(kind.rawValue)"
    }

    /// `chữ|loại` ⇒ (chữ, loại); sai dạng ⇒ `nil`.
    static func parseDetectionEntry(_ entry: String) -> (key: String, kind: LocalNameFilter.SuffixKind)? {
        let parts = entry.split(separator: "|", omittingEmptySubsequences: false).map {
            $0.trimmingCharacters(in: .whitespaces)
        }
        guard parts.count == 2, !parts[0].isEmpty, let kind = LocalNameFilter.SuffixKind(rawValue: parts[1]) else { return nil }
        return (parts[0], kind)
    }

    /// Khoá so trùng: đuôi dò so theo chữ (một chữ chỉ một loại), bộ khác so cả mục.
    static func matchKey(_ entry: String, in id: ID) -> String {
        guard id.unit == .detectionSuffix else { return entry }
        return parseDetectionEntry(entry)?.key ?? entry
    }

    // MARK: - Luật

    /// Luật dạng của một mục (chưa xét trùng). `nil` = hợp lệ.
    static func formatError(_ entry: String, in id: ID) -> String? {
        switch id.unit {
        case .character:
            let scalars = Array(entry.unicodeScalars)
            guard scalars.count == 1, LocalNameFilterRules.isLACHan(scalars[0].value) else {
                return "Mỗi mục của bộ này là đúng một chữ Hán."
            }
        case .word(let maxLength):
            let scalars = Array(entry.unicodeScalars)
            guard (1...maxLength).contains(scalars.count), scalars.allSatisfy({ LocalNameFilterRules.isLACHan($0.value) }) else {
                return "Mỗi mục của bộ này là cụm 1–\(maxLength) chữ Hán."
            }
        case .detectionSuffix:
            guard let parsed = parseDetectionEntry(entry) else { return "Mục đuôi dò phải có chữ Hán và loại." }
            let scalars = Array(parsed.key.unicodeScalars)
            guard (1...detectionKeyMaxLength).contains(scalars.count),
                  scalars.allSatisfy({ LocalNameFilterRules.isLACHan($0.value) }) else {
                return "Đuôi dò là cụm 1–\(detectionKeyMaxLength) chữ Hán."
            }
        }
        return nil
    }

    /// Luật + trùng: `replacing` = mục đang sửa (giữ chữ của nó không tính là trùng).
    func entryError(_ entry: String, in id: ID, replacing: String? = nil) -> String? {
        if let error = Self.formatError(entry, in: id) { return error }
        let key = Self.matchKey(entry, in: id)
        let replacingKey = replacing.map { Self.matchKey($0, in: id) }
        guard key != replacingKey else { return nil }
        if entries(id).contains(where: { Self.matchKey($0, in: id) == key }) {
            return "\(Self.displayKey(entry, in: id)) đã có trong bộ."
        }
        return nil
    }

    /// Chữ hiện ở thông báo (đuôi dò bỏ phần loại).
    static func displayKey(_ entry: String, in id: ID) -> String {
        matchKey(entry, in: id)
    }

    // MARK: - Ghi

    /// Thêm một mục lên đầu bộ. `nil` = đã thêm; chuỗi = lỗi.
    @discardableResult
    func add(_ entry: String, to id: ID) -> String? {
        let entry = entry.trimmingCharacters(in: .whitespacesAndNewlines)
        if let error = entryError(entry, in: id) { return error }
        return mutate(id) { list in
            guard list.count < Self.maxCount else { return "Bộ đã đủ \(Self.maxCount) mục." }
            list.insert(entry, at: 0)
            return nil
        }
    }

    /// Đổi mục `old` thành `new` tại chỗ.
    @discardableResult
    func replace(_ old: String, with new: String, in id: ID) -> String? {
        let new = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard old != new else { return nil }
        if let error = entryError(new, in: id, replacing: old) { return error }
        return mutate(id) { list in
            guard let index = list.firstIndex(of: old) else { return "Không còn \(Self.displayKey(old, in: id)) trong bộ." }
            list[index] = new
            return nil
        }
    }

    @discardableResult
    func remove(_ entry: String, from id: ID) -> String? {
        mutate(id) { list in
            guard let index = list.firstIndex(of: entry) else { return "Không còn \(Self.displayKey(entry, in: id)) trong bộ." }
            list.remove(at: index)
            return nil
        }
    }

    /// Bộ rỗng (khác "khôi phục mặc định").
    func removeAll(_ id: ID) {
        _ = mutate(id) { list in
            list.removeAll()
            return nil
        }
    }

    func restoreDefault(_ id: ID) {
        writeOverrides { $0[id.rawValue] = nil }
    }

    func restoreAllDefaults() {
        writeOverrides { $0.removeAll() }
    }

    /// Ghi trọn danh sách của bộ (trùng bản gốc ⇒ bỏ bản sửa).
    func setEntries(_ list: [String], for id: ID) {
        let defaults = defaultEntries(id)
        writeOverrides { $0[id.rawValue] = Self.sameEntries(list, defaults) ? nil : list }
    }

    /// Cùng các mục, không kể thứ tự (luật chỉ tra tập) — xoá rồi thêm lại đúng mục gốc thì bộ lại là bản gốc.
    private static func sameEntries(_ list: [String], _ defaults: [String]) -> Bool {
        list.count == defaults.count && Set(list) == Set(defaults)
    }

    /// Đọc – sửa – ghi một bộ dưới khoá.
    private func mutate(_ id: ID, _ change: (inout [String]) -> String?) -> String? {
        lock.lock()
        defer { lock.unlock() }
        var overrides = loadOverrides()
        var list = overrides[id.rawValue] ?? defaultEntries(id)
        if let error = change(&list) { return error }
        overrides[id.rawValue] = Self.sameEntries(list, defaultEntries(id)) ? nil : list
        storeOverrides(overrides)
        return nil
    }

    private func writeOverrides(_ change: (inout [String: [String]]) -> Void) {
        lock.lock()
        defer { lock.unlock() }
        var overrides = loadOverrides()
        change(&overrides)
        storeOverrides(overrides)
    }

    // MARK: - Lưu trữ

    /// Bộ đã sửa theo `rawValue`; khoá lạ (bộ của bản sau) giữ nguyên khi ghi lại.
    private func loadOverrides() -> [String: [String]] {
        guard let raw = Self.rawValue(), let data = raw.data(using: .utf8),
              let payload = try? JSONDecoder().decode(Payload.self, from: data) else { return [:] }
        return payload.sets
    }

    /// Chuỗi JSON thô đang lưu — bảng tra so chuỗi này để biết khôi phục sao lưu có đổi bộ chữ không.
    static func rawValue() -> String? {
        UserDefaults.standard.string(forKey: userDefaultsKey)
    }

    private func storeOverrides(_ overrides: [String: [String]]) {
        if overrides.isEmpty {
            UserDefaults.standard.removeObject(forKey: Self.userDefaultsKey)
        } else if let data = try? JSONEncoder().encode(Payload(format: Self.format, sets: overrides)),
                  let raw = String(data: data, encoding: .utf8) {
            // Chuỗi JSON (như các kho khác của Lọc name local) ⇒ sao lưu gói được.
            UserDefaults.standard.set(raw, forKey: Self.userDefaultsKey)
        }
        LocalNameFilterCharTables.invalidate()
    }
}
