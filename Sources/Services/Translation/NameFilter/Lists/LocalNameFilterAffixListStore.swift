import Foundation

/// Bộ máy chung của hai danh sách `chữ Hán=nghĩa|loại|vị trí` của Lọc name local, dùng chung mọi truyện: **"Hậu tố"**
/// (`LocalNameFilterSuffixStore`) và **"Tiền tố"** (`LocalNameFilterPrefixStore`, plan 2026-11-27-phan-loai-name L10). Mỗi
/// danh sách là một lớp con chỉ khai tên file gốc + khoá `UserDefaults` + danh từ hiện trên màn hình.
///
/// **Mỗi Phân loại một danh sách** (2026-12-07, anh Bửu: "Mỗi phân loại thì có danh sách tiền tố hậu tố riêng, lưu file
/// riêng đi"): Địa danh / Tổ chức / Thuật ngữ / Nhân danh là bốn danh sách tách hẳn — cùng chữ được có ở nhiều loại
/// (宫 Địa danh "cung" và 宫 Nhân danh "cung chủ" là hai mục), trùng chỉ xét **trong** một loại, lưu lại chữ đã có ⇒ cập nhật
/// nghĩa + vị trí của mục đó (không chặn), đổi Loại của mục đang sửa = chuyển sang danh sách kia. Màn danh sách vẫn hiện
/// chung bốn danh sách (`entries()`), chip loại lọc.
///
/// - **Bản gốc**: file `<bundledResourceName>.txt` trong bundle (một file, giữ nguyên cho bộ dò và bản Python), đọc **một
///   lần** lúc tạo store rồi chia theo loại (`kindBase(_:)`); app không bao giờ ghi. Cùng bộ đọc
///   `LocalNameFilterSuffixListParser`. `base` = cả file (bộ chữ của luật đọc nó).
/// - **Lớp riêng**: mỗi loại một khoá `UserDefaults` `defaultsKey(for:)` = khoá cũ + tên loại (`localNameFilterSuffixOverridesPlace`…)
///   = chuỗi JSON của `LocalNameFilterSuffixOverrides` (`entries` / `removed`) **so với bản gốc của loại đó**. Khoá vắng = đúng
///   bản gốc, nên mục mới của bản app sau tới cả người đã sửa. Khoá chữ thường ⇒ `BackupSettingsArchiver` tự gói.
/// - **Dữ liệu cũ** (một khoá `legacyDefaultsKey` cho mọi loại, trước 2026-12-07 — gồm cả bản sao lưu cũ vừa khôi phục, vì
///   khôi phục ghi thẳng khoá cũ vào `UserDefaults`): lần đọc kế tiếp tự tách sang bốn khoá (ghi đè) rồi xoá khoá cũ —
///   `LocalNameFilterSuffixOverrides.splitByKind`, danh sách nhìn thấy giữ nguyên.
/// - **Trộn**: bản gốc của loại → áp `entries` → bỏ `removed`; bốn loại gộp lại: mục tự thêm đứng đầu (theo chữ), rồi mục
///   gốc theo thứ tự file.
/// - **Riêng truyện** (2026-11-28): mỗi danh sách có thêm lớp theo truyện `bookStore` (`LocalNameFilterBookAffixStore`, cũng
///   tách theo loại). Mọi chỗ có ngữ cảnh truyện dùng danh sách hiệu lực `effective(bookId:)` = Riêng + Chung, **Riêng thắng
///   cùng chữ cùng loại**; thêm / sửa / xoá theo phạm vi + chuyển R ↔ C ở file `+Scope`.
///
/// Đọc chuỗi `UserDefaults` mỗi lần (bước khôi phục của Backup ghi thẳng `UserDefaults` có hiệu lực ngay), nhưng **nhớ bản
/// đã giải mã + đã trộn theo đúng các chuỗi đó** (`ReadCache`, 1.3.1190): màn Sửa từ của màn duyệt gọi `entries()` nhiều lần
/// mỗi lượt vẽ — mỗi lần giải mã JSON + dựng ~1.300 mục từng làm main kẹt 270–410 ms lúc mở (log máy anh Bửu 2026-12-01).
/// Chuỗi khác (ghi, khôi phục, nhập) ⇒ đọc lại. Không đi vào bộ dịch ⇒ ghi không cần dọn cache dịch hay báo rule đổi.
///
/// Ranh giới tầng: Service ⇒ không `import SwiftUI`, không `ToastManager`; lỗi trả chuỗi cho View tự báo.
class LocalNameFilterAffixListStore {
    typealias Entry = LocalNameFilterSuffixEntry
    typealias Value = LocalNameFilterSuffixEntry.Value
    typealias ItemKey = LocalNameFilterSuffixEntry.ItemKey
    typealias Kind = LocalNameFilter.SuffixKind
    typealias Overrides = LocalNameFilterSuffixOverrides
    typealias Parser = LocalNameFilterSuffixListParser

    /// Khoá `UserDefaults` **cũ** (một danh sách mọi loại, trước 2026-12-07) — chỉ còn để tách dữ liệu cũ; khoá của từng
    /// loại là `defaultsKey(for:)`.
    let legacyDefaultsKey: String
    /// Tên file gốc trong bundle, không đuôi `.txt` (XcodeGen làm phẳng thư mục ⇒ tên phải duy nhất trong cả app).
    let resourceName: String
    /// Danh từ của một mục trên màn hình / trong lỗi: "Hậu tố", "Tiền tố".
    let noun: String
    /// Bản gốc — cả file, mọi loại.
    let base: Overrides.Base
    /// Bản gốc chia theo loại (mỗi loại một danh sách).
    private let kindBases: [Kind: Overrides.Base]
    /// Danh sách **riêng truyện** cùng loại (2026-11-28) — danh sách hiệu lực của một truyện = Riêng + Chung
    /// (`effective(bookId:)`, file `+Scope`).
    let bookStore: LocalNameFilterBookAffixStore

    private let corruptLogLock = NSLock()
    private var lastCorruptRaw: String?
    private let migrationLock = NSLock()

    /// Bản đã đọc của bốn chuỗi `UserDefaults` gần nhất — xem doc của type.
    private struct ReadCache {
        let raws: [String?]
        let lists: [Kind: Overrides]
        var entries: [Entry]?
    }
    private let readCacheLock = NSLock()
    private var readCache: ReadCache?

    init(defaultsKey: String, resourceName: String, noun: String, bookStore: LocalNameFilterBookAffixStore) {
        legacyDefaultsKey = defaultsKey
        self.resourceName = resourceName
        self.noun = noun
        self.bookStore = bookStore
        let base = LocalNameFilterAffixListStore.loadBase(resourceName: resourceName, noun: noun)
        self.base = base
        var kindBases: [Kind: Overrides.Base] = [:]
        for kind in Kind.allCases {
            kindBases[kind] = Overrides.Base(lines: base.lines.filter { $0.value.kind == kind })
        }
        self.kindBases = kindBases
    }

    /// Khoá `UserDefaults` của danh sách loại `kind` (chữ thường đầu để Backup tự gói).
    func defaultsKey(for kind: Kind) -> String {
        legacyDefaultsKey + kind.storageKeySuffix
    }

    /// Bản gốc của danh sách loại `kind`.
    func kindBase(_ kind: Kind) -> Overrides.Base {
        kindBases[kind] ?? Overrides.Base(lines: [])
    }

    // MARK: - Đọc

    /// Bốn danh sách gộp cho màn quản lý: mục tự thêm đứng đầu (theo chữ, rồi theo loại), rồi mục gốc theo thứ tự file.
    func entries() -> [Entry] {
        migrateLegacyIfNeeded()
        let raws = currentRaws()
        readCacheLock.lock()
        defer { readCacheLock.unlock() }
        var cache = cachedRead(raws)
        if let entries = cache.entries { return entries }
        let entries = mergedEntries(cache.lists)
        cache.entries = entries
        readCache = cache
        return entries
    }

    /// Số mục trong danh sách — giá trị hàng danh sách ở sheet Lọc name local.
    var count: Int {
        entries().count
    }

    /// Đã có thay đổi so với bản gốc — "Khôi phục mặc định" chỉ bật khi đúng.
    var isCustomized: Bool { currentLists().values.contains { !$0.isEmpty } }

    /// Mục chữ `key` trong danh sách loại `kind` (`nil` = chưa có) — màn Sửa từ báo "đã có, sẽ cập nhật".
    func existingEntry(key: String, kind: Kind) -> Entry? {
        entries().first { $0.key == key && $0.kind == kind }
    }

    /// Nghĩa gợi ý cho một mục mới (thêm từ màn Sửa từ của màn duyệt): âm Hán-Việt đầu của từng chữ, viết thường, nối dấu
    /// cách (街 ⇒ "nhai", 兰街 ⇒ "lan nhai"). Chữ không có trong bảng phiên âm giữ nguyên.
    static func suggestedMeaning(for key: String) -> String {
        let map = TranslationManager.shared.phienAmMap
        return key.unicodeScalars
            .map { scalar -> String in
                let char = String(Character(scalar))
                return map[char].flatMap(LocalNameFilterRules.firstReading) ?? char
            }
            .joined(separator: " ")
            .lowercased()
    }

    /// Giá trị của bản gốc trong danh sách loại `kind`; `nil` = chữ không có trong bản gốc của loại đó.
    func bundledValue(for key: String, kind: Kind) -> Value? {
        kindBase(kind).linesByKey[key]?.value
    }

    // MARK: - Kiểm tra (dùng chung sheet sửa và lúc lưu)

    /// Luật khoá (1–6 chữ Hán). Không còn lỗi trùng: chữ đã có trong danh sách của loại đó thì lưu là cập nhật.
    func keyError(_ key: String) -> String? {
        Parser.keyError(key, noun: noun)
    }

    func meaningError(_ meaning: String) -> String? {
        Parser.meaningError(meaning)
    }

    // MARK: - Ghi

    /// Thêm (`original == nil`) hoặc sửa một mục vào danh sách loại `kind`. Chữ đã có trong danh sách đó ⇒ **cập nhật**
    /// nghĩa + vị trí của mục đó. `original` = mục đang sửa: khác chữ hoặc khác loại ⇒ bỏ mục cũ (đổi Loại = chuyển sang
    /// danh sách kia; mục gốc đổi loại ⇒ mục gốc bị đánh dấu xoá, mục mới là mục tự thêm). `nil` = đã lưu; chuỗi = lỗi.
    @discardableResult
    func save(key rawKey: String, meaning rawMeaning: String, kind: Kind,
              position: LocalNameFilter.MeaningPosition, replacing original: ItemKey?) -> String? {
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let meaning = rawMeaning.trimmingCharacters(in: .whitespacesAndNewlines)
        if let error = keyError(key) ?? meaningError(meaning) { return error }
        let value = Value(meaning: meaning, kind: kind, position: position)
        let before = currentLists()
        var lists = before
        if let original, original != ItemKey(key: key, kind: kind) {
            lists[original.kind]?.remove(original.key, base: kindBase(original.kind))
        }
        lists[kind]?.setValue(value, for: key, base: kindBase(kind))
        return write(lists, comparedTo: before)
    }

    /// Mục gốc ⇒ đánh dấu đã xoá (thêm lại là hiện lại); mục tự thêm ⇒ bỏ hẳn.
    @discardableResult
    func delete(key: String, kind: Kind) -> String? {
        let before = currentLists()
        var lists = before
        lists[kind]?.remove(key, base: kindBase(kind))
        return write(lists, comparedTo: before)
    }

    /// Mục gốc đã sửa ⇒ về nghĩa / vị trí của bản gốc.
    @discardableResult
    func restoreBundledValue(key: String, kind: Kind) -> String? {
        let before = currentLists()
        var lists = before
        lists[kind]?.restoreBundledValue(for: key, base: kindBase(kind))
        return write(lists, comparedTo: before)
    }

    /// Xoá cả lớp riêng của bốn loại (và khoá cũ nếu còn) ⇒ về đúng bản gốc.
    func resetToDefaults() {
        UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
        for kind in Kind.allCases {
            UserDefaults.standard.removeObject(forKey: defaultsKey(for: kind))
        }
    }

    // MARK: - Nội bộ (`currentLists` / `write` không `private` để file `+Import` đọc – trộn – ghi một lần)

    /// Lớp riêng của bốn loại (đủ bốn khoá — loại chưa sửa = rỗng).
    func currentLists() -> [Kind: Overrides] {
        migrateLegacyIfNeeded()
        let raws = currentRaws()
        readCacheLock.lock()
        defer { readCacheLock.unlock() }
        return cachedRead(raws).lists
    }

    /// Ghi các loại có lớp riêng khác `before`. Lớp rỗng ⇒ xoá khoá (giữ "vắng = bản gốc"). `nil` = đã ghi; chuỗi = lỗi
    /// đầu tiên.
    func write(_ lists: [Kind: Overrides], comparedTo before: [Kind: Overrides]) -> String? {
        var firstError: String?
        for kind in Kind.allCases {
            let overrides = lists[kind] ?? .empty
            guard overrides != (before[kind] ?? .empty) else { continue }
            if let error = write(overrides, kind: kind), firstError == nil { firstError = error }
        }
        return firstError
    }

    private func write(_ overrides: Overrides, kind: Kind) -> String? {
        let key = defaultsKey(for: kind)
        if overrides.isEmpty {
            UserDefaults.standard.removeObject(forKey: key)
            return nil
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(overrides), let raw = String(data: data, encoding: .utf8) else {
            AppLogger.shared.log("❌ [LọcName] Không mã hoá được danh sách \(noun.lowercased()) \(kind.label) riêng")
            return "Không lưu được danh sách \(noun.lowercased())."
        }
        UserDefaults.standard.set(raw, forKey: key)
        return nil
    }

    private func currentRaws() -> [String?] {
        Kind.allCases.map { UserDefaults.standard.string(forKey: defaultsKey(for: $0)) }
    }

    /// Gọi khi đang giữ `readCacheLock`: bản nhớ của đúng các chuỗi `raws`, khác chuỗi ⇒ giải mã lại (chưa trộn).
    private func cachedRead(_ raws: [String?]) -> ReadCache {
        if let cache = readCache, cache.raws == raws { return cache }
        var lists: [Kind: Overrides] = [:]
        for (index, kind) in Kind.allCases.enumerated() {
            lists[kind] = decode(raws[index], label: kind.label)
        }
        let cache = ReadCache(raws: raws, lists: lists, entries: nil)
        readCache = cache
        return cache
    }

    private func mergedEntries(_ lists: [Kind: Overrides]) -> [Entry] {
        var added: [Entry] = []
        var bundled: [ItemKey: Entry] = [:]
        for kind in Kind.allCases {
            for entry in (lists[kind] ?? .empty).merged(with: kindBase(kind)) {
                if entry.origin == .userAdded {
                    added.append(entry)
                } else {
                    bundled[ItemKey(key: entry.key, kind: kind)] = entry
                }
            }
        }
        added.sort { lhs, rhs in
            lhs.key != rhs.key ? lhs.key < rhs.key : lhs.kind.sortIndex < rhs.kind.sortIndex
        }
        var result = added
        result.reserveCapacity(added.count + bundled.count)
        for line in base.lines {
            if let entry = bundled[ItemKey(key: line.key, kind: line.value.kind)] { result.append(entry) }
        }
        return result
    }

    /// Khoá cũ còn (lần đầu chạy bản tách loại, hoặc vừa khôi phục bản sao lưu cũ) ⇒ tách sang bốn khoá (ghi đè) rồi xoá
    /// khoá cũ. JSON cũ hỏng ⇒ chỉ xoá khoá cũ (bản hỏng vốn đã bị coi như rỗng).
    private func migrateLegacyIfNeeded() {
        guard UserDefaults.standard.object(forKey: legacyDefaultsKey) != nil else { return }
        migrationLock.lock()
        defer { migrationLock.unlock() }
        guard let raw = UserDefaults.standard.string(forKey: legacyDefaultsKey) else {
            UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
            return
        }
        guard let data = raw.data(using: .utf8),
              let legacy = try? JSONDecoder().decode(Overrides.self, from: data) else {
            AppLogger.shared.log("❌ [LọcName] Lớp riêng cũ của danh sách \(noun.lowercased()) hỏng, bỏ qua khi tách theo loại")
            UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
            return
        }
        let lists = legacy.splitByKind(base: base, kindBases: kindBases)
        // Ghi đè cả bốn khoá — loại rỗng cũng xoá khoá đang có (bản sao lưu cũ thay hẳn danh sách hiện tại).
        for kind in Kind.allCases {
            if let error = write(lists[kind] ?? .empty, kind: kind) {
                AppLogger.shared.log("❌ [LọcName] Tách danh sách \(noun.lowercased()) cũ theo loại lỗi: \(error)")
                return
            }
        }
        UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
        AppLogger.shared.log("🗂️ [LọcName] Đã tách danh sách \(noun.lowercased()) cũ thành \(Kind.allCases.count) danh sách theo loại")
    }

    /// Khoá vắng hoặc JSON hỏng ⇒ lớp rỗng (= bản gốc): dữ liệu hỏng không được làm bộ lọc mất hết mục.
    private func decode(_ raw: String?, label: String) -> Overrides {
        guard let raw, let data = raw.data(using: .utf8) else { return .empty }
        guard let decoded = try? JSONDecoder().decode(Overrides.self, from: data) else {
            // Đọc cả trong `body` (kiểm từng phím gõ ở sheet sửa) ⇒ chỉ log **một lần** cho mỗi chuỗi hỏng.
            corruptLogLock.lock()
            let isNew = lastCorruptRaw != raw
            lastCorruptRaw = raw
            corruptLogLock.unlock()
            if isNew {
                AppLogger.shared.log("❌ [LọcName] Lớp riêng danh sách \(noun.lowercased()) \(label) hỏng, tạm dùng bản gốc")
            }
            return .empty
        }
        return decoded
    }

    private static func loadBase(resourceName: String, noun: String) -> Overrides.Base {
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            AppLogger.shared.log("❌ [LọcName] Không đọc được \(resourceName).txt trong bundle — chỉ còn \(noun.lowercased()) tự thêm")
            return Overrides.Base(lines: [])
        }
        let parsed = Parser.parse(text)
        if parsed.invalidLineCount > 0 {
            AppLogger.shared.log("❌ [LọcName] \(resourceName).txt có \(parsed.invalidLineCount) dòng sai, đã bỏ qua")
        }
        return Overrides.Base(lines: parsed.lines)
    }
}

extension LocalNameFilter.SuffixKind {
    /// Đuôi khoá `UserDefaults` của danh sách loại này ("Place", "Sect", "Term", "Person") — nối sau khoá cũ của danh
    /// sách Chung / Riêng truyện.
    var storageKeySuffix: String {
        rawValue.prefix(1).uppercased() + rawValue.dropFirst()
    }

    /// Thứ tự loại trên màn hình (= thứ tự khai báo).
    var sortIndex: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }
}
