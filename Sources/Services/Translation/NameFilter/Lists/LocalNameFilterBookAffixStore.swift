import Foundation

/// Danh sách **"Hậu tố" / "Tiền tố" riêng truyện** của Lọc name local (2026-11-28, plan "Tiền tố hậu tố riêng truyện" mục
/// B4–B5, mockup https://claude.ai/artifact/JwiiU3XFYTk7Rz1hAMS7G2 khung M3 / M5 / M6) — lớp thứ hai bên cạnh danh sách
/// Chung (`LocalNameFilterSuffixStore` / `LocalNameFilterPrefixStore`, cùng dạng mục `chữ Hán=nghĩa|loại|vị trí`).
///
/// - **Mỗi Phân loại một danh sách** (2026-12-07, anh Bửu: "Mỗi phân loại thì có danh sách tiền tố hậu tố riêng, lưu file
///   riêng đi"): `UserDefaults` khoá `localNameFilterBookSuffixes` / `localNameFilterBookPrefixes` + tên loại (`…Place`,
///   `…Sect`, `…Term`, `…Person`) = chuỗi JSON `{bookId: [{key, meaning, kind, position}]}`; chỉ giữ truyện có mục (hết mục
///   ⇒ bỏ truyện, hết truyện ⇒ xoá khoá). Khoá chữ thường không dấu chấm ⇒ `BackupSettingsArchiver` tự gói. Khoá cũ không
///   tên loại (một danh sách mọi loại — gồm bản sao lưu cũ vừa khôi phục) tự tách sang bốn khoá (ghi đè) ở lần đọc kế tiếp.
/// - **Thứ tự**: trong một loại, mục mới thêm đứng đầu; sửa (kể cả đổi chữ) giữ chỗ. Danh sách gộp đi theo thứ tự loại.
/// - **Luật**: khoá + nghĩa như danh sách Chung (`LocalNameFilterSuffixListParser`); lưu chữ đã có trong danh sách của
///   loại đó ⇒ **cập nhật** mục đó (không chặn). Cùng chữ với một mục Chung thì được — ở danh sách hiệu lực bản Riêng thắng
///   khi cùng loại (`LocalNameFilterAffixListStore.effective`).
/// - **Đổi nguồn** (`BookSourceMigrator.copyBookScopedSettings`): `copy(from:to:)` gộp theo chữ trong từng loại, mục truyện
///   cũ thắng (như từ điển riêng 1.3.946 — "đích đã có thì giữ" từng làm mất mục). **Xoá**: `remove(bookId:)` ở
///   `removeBookScopedSettings` và `BookStorageManager.deleteBookSideData`.
/// - Đọc chuỗi `UserDefaults` mỗi lần (khôi phục Backup có hiệu lực ngay) nhưng nhớ bảng đã giải mã **theo đúng chuỗi đó**
///   (1.3.1190 — giải mã JSON mọi truyện ở mỗi lượt vẽ màn Sửa từ góp phần làm main kẹt lúc mở); đọc – sửa – ghi tuần tự
///   bằng khoá (đổi nguồn chạy ngoài main). Không đi vào bộ dịch ⇒ ghi không dọn cache dịch, không báo rule đổi.
///
/// Ranh giới tầng: Service ⇒ không `import SwiftUI`, không `ToastManager`; lỗi trả chuỗi cho View tự báo.
final class LocalNameFilterBookAffixStore: @unchecked Sendable {
    typealias Entry = LocalNameFilterSuffixEntry
    typealias ItemKey = LocalNameFilterSuffixEntry.ItemKey
    typealias Kind = LocalNameFilter.SuffixKind
    typealias Parser = LocalNameFilterSuffixListParser
    typealias Table = [String: [StoredItem]]

    static let suffixes = LocalNameFilterBookAffixStore(defaultsKey: "localNameFilterBookSuffixes", noun: "Hậu tố")
    static let prefixes = LocalNameFilterBookAffixStore(defaultsKey: "localNameFilterBookPrefixes", noun: "Tiền tố")

    /// Một mục trong JSON (không `private` để file `+Import` dựng mục từ dòng file).
    struct StoredItem: Codable, Equatable {
        let key: String
        let meaning: String
        let kind: LocalNameFilter.SuffixKind
        let position: LocalNameFilter.MeaningPosition
    }

    /// Khoá `UserDefaults` **cũ** (một danh sách mọi loại) — chỉ còn để tách dữ liệu cũ; khoá từng loại là `defaultsKey(for:)`.
    let legacyDefaultsKey: String
    /// Danh từ của một mục trong lỗi: "Hậu tố", "Tiền tố".
    let noun: String

    /// Khoá đọc – sửa – ghi (không `private` để file `+Import` trộn rồi ghi một lần dưới cùng khoá).
    let lock = NSLock()
    private let corruptLogLock = NSLock()
    private var lastCorruptRaw: String?
    /// Bảng đã giải mã của chuỗi `UserDefaults` gần nhất theo loại (khoá riêng — `currentTable` được gọi cả khi đang giữ
    /// `lock`).
    private let tableCacheLock = NSLock()
    private var tableCache: [Kind: (raw: String, table: Table)] = [:]

    private init(defaultsKey: String, noun: String) {
        legacyDefaultsKey = defaultsKey
        self.noun = noun
    }

    /// Khoá `UserDefaults` của danh sách loại `kind`.
    func defaultsKey(for kind: Kind) -> String {
        legacyDefaultsKey + kind.storageKeySuffix
    }

    // MARK: - Đọc

    /// Mục riêng của truyện theo thứ tự loại (trong một loại: mới thêm đứng đầu) — cùng kiểu với danh sách Chung để màn
    /// danh sách vẽ chung hàng (`origin` luôn `.userAdded`, không có bản gốc). `bookId` rỗng ⇒ rỗng.
    func entries(bookId: String) -> [Entry] {
        items(bookId: bookId).map(Self.entry)
    }

    /// Mục riêng của truyện đúng dạng bộ lọc dùng.
    func affixes(bookId: String) -> [LocalNameFilter.Suffix] {
        items(bookId: bookId).map {
            LocalNameFilter.Suffix(key: $0.key, meaning: $0.meaning, kind: $0.kind, position: $0.position)
        }
    }

    func count(bookId: String) -> Int {
        items(bookId: bookId).count
    }

    /// Mục riêng chữ `key` loại `kind` của truyện (`nil` = chưa có).
    func entry(bookId: String, key: String, kind: Kind) -> Entry? {
        guard !bookId.isEmpty else { return nil }
        migrateLegacyIfNeeded()
        return (currentTable(kind: kind)[bookId] ?? []).first { $0.key == key }.map(Self.entry)
    }

    /// Truyện có mục riêng chữ `key` loại `kind` (mục Chung cùng chữ cùng loại bị che ở danh sách hiệu lực).
    func contains(bookId: String, key: String, kind: Kind) -> Bool {
        entry(bookId: bookId, key: key, kind: kind) != nil
    }

    // MARK: - Kiểm tra

    /// Luật khoá (1–6 chữ Hán) + phải có truyện. Không còn lỗi trùng: chữ đã có thì lưu là cập nhật.
    func keyError(_ key: String, bookId: String) -> String? {
        if let error = Parser.keyError(key, noun: noun) { return error }
        if bookId.isEmpty { return "Không có truyện để lưu \(noun.lowercased()) riêng." }
        return nil
    }

    func meaningError(_ meaning: String) -> String? {
        Parser.meaningError(meaning)
    }

    // MARK: - Ghi

    /// Thêm hoặc sửa một mục riêng vào danh sách loại `kind`. Chữ đã có trong danh sách đó ⇒ cập nhật tại chỗ; chưa có ⇒
    /// thêm đầu danh sách. `original` = mục riêng đang sửa của **chính truyện này** (thêm mới / chuyển từ Chung sang ⇒
    /// `nil`): cùng loại ⇒ thay tại chỗ (đổi chữ trùng một mục khác ⇒ cập nhật mục kia, bỏ mục đang sửa); khác loại ⇒ bỏ
    /// khỏi danh sách cũ (ghi đích trước, bỏ sau — lỗi giữa chừng thì mục có ở cả hai, không mất). `nil` = đã lưu; chuỗi =
    /// lỗi (không ghi gì).
    @discardableResult
    func save(bookId: String, key rawKey: String, meaning rawMeaning: String, kind: Kind,
              position: LocalNameFilter.MeaningPosition, replacing original: ItemKey?) -> String? {
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let meaning = rawMeaning.trimmingCharacters(in: .whitespacesAndNewlines)
        migrateLegacyIfNeeded()
        lock.lock()
        defer { lock.unlock() }
        if let error = keyError(key, bookId: bookId) ?? meaningError(meaning) { return error }
        let item = StoredItem(key: key, meaning: meaning, kind: kind, position: position)
        var table = currentTable(kind: kind)
        var list = table[bookId] ?? []
        let existingIndex = list.firstIndex { $0.key == key }
        var source: (kind: Kind, table: Table)?
        if let original, original.kind == kind, let originalIndex = list.firstIndex(where: { $0.key == original.key }) {
            if let existingIndex, existingIndex != originalIndex {
                list[existingIndex] = item
                list.remove(at: originalIndex)
            } else {
                list[originalIndex] = item
            }
        } else {
            if let existingIndex {
                list[existingIndex] = item
            } else {
                list.insert(item, at: 0)
            }
            if let original, original.kind != kind {
                var sourceTable = currentTable(kind: original.kind)
                if let sourceList = sourceTable[bookId], sourceList.contains(where: { $0.key == original.key }) {
                    let kept = sourceList.filter { $0.key != original.key }
                    sourceTable[bookId] = kept.isEmpty ? nil : kept
                    source = (original.kind, sourceTable)
                }
            }
        }
        table[bookId] = list
        if let error = write(table, kind: kind) { return error }
        if let source { return write(source.table, kind: source.kind) }
        return nil
    }

    /// Bỏ mục riêng chữ `key` loại `kind` (không có ⇒ không làm gì). `nil` = xong; chuỗi = lỗi.
    @discardableResult
    func delete(bookId: String, key: String, kind: Kind) -> String? {
        migrateLegacyIfNeeded()
        lock.lock()
        defer { lock.unlock() }
        var table = currentTable(kind: kind)
        guard let list = table[bookId], list.contains(where: { $0.key == key }) else { return nil }
        let kept = list.filter { $0.key != key }
        table[bookId] = kept.isEmpty ? nil : kept
        return write(table, kind: kind)
    }

    /// Xoá cả danh sách riêng (mọi loại) của một truyện (xoá truyện, bản cũ sau mốc chốt đổi nguồn).
    func remove(bookId: String) {
        guard !bookId.isEmpty else { return }
        migrateLegacyIfNeeded()
        lock.lock()
        defer { lock.unlock() }
        for kind in Kind.allCases {
            var table = currentTable(kind: kind)
            guard table[bookId] != nil else { continue }
            table[bookId] = nil
            write(table, kind: kind)
        }
    }

    /// Đổi nguồn: gộp danh sách riêng của truyện cũ vào truyện đích theo chữ, từng loại — mục truyện cũ thắng và đứng
    /// trước, mục chỉ truyện đích có giữ nguyên. Không xoá gì; chạy lại nhiều lần cho cùng kết quả.
    func copy(from oldBookId: String, to newBookId: String) {
        guard !oldBookId.isEmpty, !newBookId.isEmpty, oldBookId != newBookId else { return }
        migrateLegacyIfNeeded()
        lock.lock()
        defer { lock.unlock() }
        for kind in Kind.allCases {
            var table = currentTable(kind: kind)
            guard let old = table[oldBookId], !old.isEmpty else { continue }
            let oldKeys = Set(old.map(\.key))
            let merged = old + (table[newBookId] ?? []).filter { !oldKeys.contains($0.key) }
            guard merged != table[newBookId] else { continue }
            table[newBookId] = merged
            write(table, kind: kind)
        }
    }

    // MARK: - Nội bộ

    private static func entry(_ item: StoredItem) -> Entry {
        Entry(key: item.key, value: Entry.Value(meaning: item.meaning, kind: item.kind, position: item.position),
              origin: .userAdded, bundledValue: nil)
    }

    private func items(bookId: String) -> [StoredItem] {
        guard !bookId.isEmpty else { return [] }
        migrateLegacyIfNeeded()
        return Kind.allCases.flatMap { currentTable(kind: $0)[bookId] ?? [] }
    }

    /// Bảng của danh sách loại `kind`. Khoá vắng hoặc JSON hỏng ⇒ rỗng (log ❌ một lần cho mỗi chuỗi hỏng). Không tách dữ
    /// liệu cũ — chỗ gọi đã gọi `migrateLegacyIfNeeded()` trước khi giữ `lock`.
    func currentTable(kind: Kind) -> Table {
        guard let raw = UserDefaults.standard.string(forKey: defaultsKey(for: kind)) else { return [:] }
        tableCacheLock.lock()
        defer { tableCacheLock.unlock() }
        if let cache = tableCache[kind], cache.raw == raw { return cache.table }
        guard let decoded = decode(raw) else { return [:] }
        // Mục sai loại (JSON sửa tay) vẫn nằm ở danh sách này — loại của danh sách thắng.
        let table = decoded.mapValues { items in
            items.map { $0.kind == kind ? $0 : StoredItem(key: $0.key, meaning: $0.meaning, kind: kind, position: $0.position) }
        }
        tableCache[kind] = (raw, table)
        return table
    }

    /// Gọi khi đang giữ `lock`. Bảng rỗng ⇒ xoá khoá. `nil` = đã ghi; chuỗi = lỗi.
    @discardableResult
    func write(_ table: Table, kind: Kind) -> String? {
        let key = defaultsKey(for: kind)
        let cleaned = table.filter { !$0.key.isEmpty && !$0.value.isEmpty }
        if cleaned.isEmpty {
            UserDefaults.standard.removeObject(forKey: key)
            return nil
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(cleaned), let raw = String(data: data, encoding: .utf8) else {
            AppLogger.shared.log("❌ [LọcName] Không mã hoá được danh sách \(noun.lowercased()) \(kind.label) riêng truyện")
            return "Không lưu được danh sách \(noun.lowercased()) riêng."
        }
        UserDefaults.standard.set(raw, forKey: key)
        return nil
    }

    private func decode(_ raw: String) -> Table? {
        guard let data = raw.data(using: .utf8), let decoded = try? JSONDecoder().decode(Table.self, from: data) else {
            corruptLogLock.lock()
            let isNew = lastCorruptRaw != raw
            lastCorruptRaw = raw
            corruptLogLock.unlock()
            if isNew {
                AppLogger.shared.log("❌ [LọcName] Danh sách \(noun.lowercased()) riêng truyện hỏng, tạm coi như rỗng")
            }
            return nil
        }
        return decoded
    }

    /// Khoá cũ còn (lần đầu chạy bản tách loại, hoặc vừa khôi phục bản sao lưu cũ) ⇒ chia mục theo loại sang bốn khoá
    /// (ghi đè — loại không có mục nào thì xoá khoá) rồi xoá khoá cũ. Không gọi khi đang giữ `lock` (không `private` để
    /// file `+Import` gọi trước khi khoá).
    func migrateLegacyIfNeeded() {
        guard UserDefaults.standard.object(forKey: legacyDefaultsKey) != nil else { return }
        lock.lock()
        defer { lock.unlock() }
        guard let raw = UserDefaults.standard.string(forKey: legacyDefaultsKey), let legacy = decode(raw) else {
            UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
            return
        }
        var tables: [Kind: Table] = [:]
        for (bookId, items) in legacy {
            for item in items {
                var list = tables[item.kind, default: [:]][bookId] ?? []
                guard !list.contains(where: { $0.key == item.key }) else { continue }
                list.append(item)
                tables[item.kind, default: [:]][bookId] = list
            }
        }
        for kind in Kind.allCases {
            if let error = write(tables[kind] ?? [:], kind: kind) {
                AppLogger.shared.log("❌ [LọcName] Tách danh sách \(noun.lowercased()) riêng truyện cũ theo loại lỗi: \(error)")
                return
            }
        }
        UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
        AppLogger.shared.log("🗂️ [LọcName] Đã tách danh sách \(noun.lowercased()) riêng truyện cũ theo loại")
    }
}
